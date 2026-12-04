// omp tool `sandbox_task`: hands a task to `sandbox-omp`, which runs a separate omp
// in a throwaway Kata VM on a copy of the git worktree. Returns that omp's answer and
// the path of its patch; the patch is never applied here.
import type { CustomToolFactory } from "@oh-my-pi/pi-coding-agent";

const factory: CustomToolFactory = pi => ({
	name: "sandbox_task",
	label: "Sandbox Task",
	summary: "Run a task with omp in a throwaway Kata VM on a copy of the repo; returns answer + patch path",
	description: [
		"Run a task with a separate omp inside a throwaway Kata VM (own kernel) on a copy of a git worktree:",
		"tracked plus untracked-but-not-ignored files, no history, no ignored files such as .env.",
		"The VM has no credentials of its own (model calls go through a scoped gateway) and reaches only",
		"that gateway, DNS and the hosts Nix needs for this flake. Use it for untrusted or risky work.",
		"Takes minutes. Returns the VM omp's final answer and the path of a patch with its file changes;",
		"the patch is NOT applied: review it, then `git apply <patch>` if it is right.",
		"Write `task` as a complete, self-contained assignment: the VM omp sees only the repo and the task.",
	].join("\n"),
	parameters: pi.zod.object({
		task: pi.zod.string().describe("Self-contained assignment for the sandboxed omp"),
		model: pi.zod.string().optional().describe("Model for the VM omp, e.g. anthropic/claude-opus-5-5"),
		maxCost: pi.zod.number().positive().optional().describe("Spend cap in USD (default 5)"),
		maxTime: pi.zod.string().optional().describe("Time cap, e.g. 30m (default 30m)"),
		dir: pi.zod.string().optional().describe("Worktree to copy (default: the session's repository)"),
	}),
	approval: "exec",

	async execute(_toolCallId, params, onUpdate, _ctx, signal) {
		const args = ["--max-cost", String(params.maxCost ?? 5), "--max-time", params.maxTime ?? "30m", "-C", params.dir ?? pi.cwd];
		if (params.model) args.push("-m", params.model);
		args.push("--", params.task);

		const sandboxOmp = Bun.which("sandbox-omp");
		if (!sandboxOmp) throw new Error("sandbox-omp is not on PATH: the agent sandbox only runs on its node (shredder)");
		const proc = Bun.spawn([sandboxOmp, ...args], { cwd: pi.cwd, stdout: "pipe", stderr: "pipe" });
		let pod: string | undefined;
		// Cancelled: delete the VM directly (sandbox-omp's TERM trap only runs once its
		// current step ends), then stop the script
		const onAbort = () => {
			if (pod) {
				const kubeconfig = Bun.env.SANDBOX_KUBECONFIG ?? `${Bun.env.HOME}/.kube/agent-sandbox.yaml`;
				Bun.spawn(["kubectl", "--kubeconfig", kubeconfig, "-n", "agent-sandbox", "delete", "pod", pod, "--wait=false"], {
					stdout: "ignore",
					stderr: "ignore",
				});
			}
			proc.kill("SIGTERM");
		};
		signal?.addEventListener("abort", onAbort, { once: true });

		// stderr carries progress ("sandbox-omp: …" lines); stream them as they arrive
		const log: string[] = [];
		const readStderr = (async () => {
			const decoder = new TextDecoder();
			let pending = "";
			for await (const chunk of proc.stderr) {
				pending += decoder.decode(chunk, { stream: true });
				const lines = pending.split("\n");
				pending = lines.pop() ?? "";
				for (const line of lines) {
					if (!line.trim()) continue;
					log.push(line);
					pod ??= /starting VM (\S+)/.exec(line)?.[1];
					if (line.startsWith("sandbox-omp:")) {
						onUpdate?.({ content: [{ type: "text", text: line }], details: { phase: "running" } });
					}
				}
			}
			if (pending.trim()) log.push(pending);
		})();
		const [answer, exitCode] = await Promise.all([new Response(proc.stdout).text(), proc.exited, readStderr]);
		signal?.removeEventListener("abort", onAbort);
		if (signal?.aborted) throw new Error("Cancelled; the sandbox VM was deleted");

		const all = log.join("\n");
		const outDir = /\(output: ([^)]+)\)/.exec(all)?.[1];
		const patchMatch = /changes: (\S+) \((\d+) files\)/.exec(all);
		if (!pod) throw new Error(`sandbox-omp failed before starting a VM (exit ${exitCode}):\n${all}`);

		const footer = [
			"",
			"---",
			`sandbox VM ${pod}: omp exited ${exitCode}${outDir ? `; logs in ${outDir}` : ""}`,
			patchMatch
				? `patch (not applied): ${patchMatch[1]} (${patchMatch[2]} files); review, then: git apply ${patchMatch[1]}`
				: "no file changes",
		].join("\n");
		return {
			content: [{ type: "text", text: `${answer.trimEnd()}${footer}` }],
			details: { pod, outDir, exitCode, patch: patchMatch?.[1], filesChanged: patchMatch ? Number(patchMatch[2]) : 0 },
		};
	},
});

export default factory;
