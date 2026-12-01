hl.on("hyprland.start", function()
    hl.exec_cmd("mkdir -p ~/Pictures/Screenshots")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
end)
