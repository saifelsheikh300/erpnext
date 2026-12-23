@echo off
chcp 1256 >nul
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "VMNAME=ERPNext"
set "HOSTPORT=2222"
set "SSHUSER=saif"
set "PLINK=%~dp0plink.exe"
set "KEY=%~dp0erpnext.ppk"
set "VBOX=%~dp0VBoxManage.exe"
if not exist "%VBOX%" set "VBOX=%ProgramFiles%\Oracle\VirtualBox\VBoxManage.exe"

echo ============================================
echo   ÇÓÊÑÌÇÚ äÓÎÉ ÇÍÊíÇØíÉ áÜ ERPNext
echo ============================================
echo.

call :port_ok
if not errorlevel 1 goto ssh_ok

echo [1/3] ÇáÌåÇÒ ãÔ ÔÛÇá (ãäÝÐ %HOSTPORT% ãÔ ÈíÑÏ). ÈÔÛáå ÏáæÞÊí...
if not exist "%VBOX%" (
  echo [ÎØÃ] ãÔ áÇÞí VBoxManage.exe.
  echo        ÏæÑÊ Ýí ãÌáÏ restore-click æÝí Program Files.
  goto end
)
"%VBOX%" startvm "%VMNAME%" --type headless
if errorlevel 1 (
  echo [ÎØÃ] VirtualBox ÑÝÖ íÔÛá ÇáÌåÇÒ "%VMNAME%".
  echo        ÇÊÃßÏ Åä ÇÓã ÇáÌåÇÒ Ýí VirtualBox åæ "%VMNAME%" ÈÇáÙÈØ.
  goto end
)

echo [2/3] ãÓÊäí ÇáÌåÇÒ íÞæã (áÍÏ 3 ÏÞÇíÞ)...
set /a tries=0
:waitloop
timeout /t 5 /nobreak >nul
call :port_ok
if not errorlevel 1 goto ssh_ok
set /a tries+=1
if %tries% lss 36 goto waitloop

echo [ÎØÃ] ÇáÌåÇÒ ãÔ ÞÇã ÈÚÏ 3 ÏÞÇíÞ.
echo        ÇÝÊÍ VirtualBox æÔæÝ ÔÇÔÉ ÇáÌåÇÒ¡ æÈÚÏåÇ ÔÛá ÇáãáÝ ÊÇäí.
goto end

:ssh_ok
echo [3/3] ÏÎáÊ Úáì ÃæÈæäÊæ¡ ÈÔÛá ÓßÑÈÊ ÇáÇÓÊÑÌÇÚ...
echo.
if not exist "%PLINK%" (
  echo [ÎØÃ] ãÔ áÇÞí plink.exe Ìæå ãÌáÏ restore-click.
  goto end
)
if not exist "%KEY%" (
  echo [ÎØÃ] ãÔ áÇÞí erpnext.ppk Ìæå ãÌáÏ restore-click.
  goto end
)

"%PLINK%" -ssh -P %HOSTPORT% -i "%KEY%" -batch %SSHUSER%@127.0.0.1 "bash -lc 'curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext/main/restore-backup.sh | bash'"

echo.
echo ============================================
echo   ÎáÕ. áæ Ýíå ÑÓÇáÉ ÎØÃ ÝæÞ¡ ÕæÑåÇ æÇÈÚÊåÇ.
echo ============================================
goto end

:port_ok
netstat -an | find ":%HOSTPORT%" | find "LISTENING" >nul
exit /b %errorlevel%

:end
echo.
pause
endlocal
