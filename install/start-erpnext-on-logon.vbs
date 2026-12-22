' Starts the Ubuntu WSL distro hidden at Windows logon.
' systemd then brings up the "erpnext" service on its own.
' Put this file in: shell:startup
Set sh = CreateObject("WScript.Shell")
sh.Run "wsl.exe -d Ubuntu-24.04 -u root --exec sleep infinity", 0, False
