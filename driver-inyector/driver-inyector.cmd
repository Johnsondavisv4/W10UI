@setlocal DisableDelayedExpansion
@echo off
:: enable debug mode, you must also set target in config.ini
set _Debug=0

:: when changing below options, recommended to set the new values between = and " marks

:: target distribution, wim file or offline image
:: leave it blank to automatically detect wim file next to the script or select from menu
set "Target="

:: dism.exe tool custom path (if Host OS is Win8.1 or earlier and no Win10 ADK installed)
set "DismRoot=dism.exe"

:: inject drivers into winre.wim if detected inside install.wim
set WinRE=1

:: optional, set directory for temporary scratch/xml files (default is on the same drive as the script)
set "_CabDir=W10UItemp"

:: optional, set mount directory for updating wim files (default is on the same drive as the script)
set "MountDir=W10UImount"
set "WinreMount=W10UImountre"

:: detect and use wimlib-imagex.exe for optimizing/exporting wim files
set UseWimlib=0

:: custom folder path for drivers - default is "Drivers" folder next to the script
:: the folder must contain subfolder for each drivers target:
:: ALL   / drivers will be added to all wim files
:: OS    / drivers will be added to install.wim only
:: WinPE / drivers will be added to boot.wim / winre.wim only
set "Drv_Source=\Drivers"

:: ### Options for distribution target only ###

:: convert install.wim to install.esd
:: warning: the process will consume very high amount of CPU and RAM resources
set wim2esd=0

:: create new iso file
:: require either of: Win10 ADK, oscdimg.exe, cdimage.exe, Windows Powershell
set ISO=1

:: delete DVD distribution folder after creating updated ISO
set Delete_Source=0

:: ###################################################################
:: # NORMALLY THERE IS NO NEED TO CHANGE ANYTHING BELOW THIS COMMENT #
:: ###################################################################

set "_cmdf=%~f0"
if exist "%SystemRoot%\Sysnative\cmd.exe" (
setlocal EnableDelayedExpansion
start %SystemRoot%\Sysnative\cmd.exe /c ""!_cmdf!" %*"
exit /b
)
if exist "%SystemRoot%\SysArm32\cmd.exe" if /i %PROCESSOR_ARCHITECTURE%==AMD64 (
setlocal EnableDelayedExpansion
start %SystemRoot%\SysArm32\cmd.exe /c ""!_cmdf!" %*"
exit /b
)

set "SysPath=%SystemRoot%\System32"
if exist "%SystemRoot%\Sysnative\reg.exe" (set "SysPath=%SystemRoot%\Sysnative")
set "Path=%SysPath%;%SystemRoot%;%SysPath%\Wbem;%SysPath%\WindowsPowerShell\v1.0\"
set "xOS=amd64"
if /i "%PROCESSOR_ARCHITECTURE%"=="arm64" set "xOS=arm64"
if /i "%PROCESSOR_ARCHITECTURE%"=="x86" if "%PROCESSOR_ARCHITEW6432%"=="" set "xOS=x86"
if /i "%PROCESSOR_ARCHITEW6432%"=="amd64" set "xOS=amd64"
if /i "%PROCESSOR_ARCHITEW6432%"=="arm64" set "xOS=arm64"
set "_Null=1>nul 2>nul"
set "_err===== ERROR ===="
set "_psc=powershell -nop -c"
set winbuild=1
for /f "tokens=6 delims=[]. " %%# in ('ver') do set winbuild=%%#
set _cwmi=0
for %%# in (wmic.exe) do @if not "%%~$PATH:#"=="" (
cmd /c "wmic path Win32_ComputerSystem get CreationClassName /value" 2>nul | find /i "ComputerSystem" 1>nul && set _cwmi=1
)
set _pwsh=1
for %%# in (powershell.exe) do @if "%%~$PATH:#"=="" set _pwsh=0
cmd /c "%_psc% "$ExecutionContext.SessionState.LanguageMode"" | find /i "FullLanguage" 1>nul || (set _pwsh=0)
if %_cwmi% equ 0 if %_pwsh% equ 0 goto :E_PWS
reg.exe query HKU\S-1-5-19 %_Null% || goto :E_Admin
set "_oscdimg=%SysPath%\oscdimg.exe"
set "_Pkt=31bf3856ad364e35"
set "_batf=%~f0"
set "_batp=%_batf:'=''%"
set "_log=%~dpn0"
set "_work=%~dp0"
set "_work=%_work:~0,-1%"
for /f "skip=2 tokens=2*" %%a in ('reg.exe query "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" /v Desktop') do call set "_dsk=%%b"
if exist "%PUBLIC%\Desktop\desktop.ini" set "_dsk=%PUBLIC%\Desktop"
setlocal EnableDelayedExpansion

if %_Debug% equ 0 (
  set "_Nul1=1>nul"
  set "_Nul2=2>nul"
  set "_Nul6=2^>nul"
  set "_Nul3=1>nul 2>nul"
  set "_Pause=pause >nul"
  set "_Goto=goto :mainmenu"
  goto :Begin
)
  set "_Nul1="
  set "_Nul2="
  set "_Nul6="
  set "_Nul3="
  set "_Pause="
  set "_Goto=goto :mainmenu"
copy /y nul "!_work!\#.rw" %_Null% && (if exist "!_work!\#.rw" del /f /q "!_work!\#.rw") || (set "_log=!_dsk!\%~n0")
set "_suf="
if %_Debug% neq 0 if exist "!_log!_Debug.log" (
set /a _suf=%random%
)
echo.
echo Running Driver Injector in Debug Mode...
echo The window will be closed when finished
@echo on
@prompt $G
@call :Begin >"!_log!_tmp.log" 2>&1 &cmd /u /c type "!_log!_tmp.log">"!_log!_Debug!_suf!.log"&del "!_log!_tmp.log"
@title %ComSpec%
@exit /b

:Begin
title Driver Injector for Windows NT 10.0
set "_dLog=%SystemRoot%\Logs\DISM"
cd /d "!_work!"
if not exist "config.ini" goto :proceed
find /i "[DriverInjector-Configuration]" config.ini %_Nul1% || goto :proceed
setlocal DisableDelayedExpansion
for %%# in (
target
dismroot
usewimlib
_cabdir
mountdir
winremount
wim2esd
iso
delete_source
drv_source
) do (
call :ReadINI %%#
)
setlocal EnableDelayedExpansion
goto :proceed

:ReadINI
find /i "%1 " config.ini >nul || goto :eof
for /f "skip=2 tokens=1* delims==" %%A in ('find /i "%1 " config.ini') do call set "%1=%%~B"
goto :eof

:proceed
set _configured=0
if "!dismroot!"=="" set "DismRoot=dism.exe"
if "!_cabdir!"=="" set "_CabDir=W10UItemp"
if "!mountdir!"=="" set "MountDir=W10UImount"
if "!winremount!"=="" set "WinreMount=W10UImountre"
if "%WinRE%"=="" set WinRE=1
if "%UseWimlib%"=="" set UseWimlib=0
if "%ISO%"=="" set ISO=1
if "%Delete_Source%"=="" set Delete_Source=0
if "%Drv_Source%"=="" set "Drv_Source=\Drivers"
if "%wim2esd%"=="" set wim2esd=0
set _wimlib=
set _wlib=0
for %%# in (wimlib-imagex.exe) do @if not "%%~$PATH:#"=="" (
set _wimlib=wimlib-imagex.exe
)
if not defined _wimlib (
if exist "wimlib-imagex.exe" set _wimlib="!_work!\wimlib-imagex.exe"
if exist "bin\wimlib-imagex.exe" set _wimlib="!_work!\bin\wimlib-imagex.exe"
if /i %xOS%==amd64 if exist "bin\bin64\wimlib-imagex.exe" set _wimlib="!_work!\bin\bin64\wimlib-imagex.exe"
)
if defined _wimlib (
if %UseWimlib% equ 1 set _wlib=1
)
if "!Drv_Source!"=="\Drivers" set "Drv_Source=!_work!\Drivers"
call :DrvScan
set _ADK=0
set "showdism=Host OS"
set "_dism2=%dismroot% /English /NoRestart /ScratchDir"
if /i not "!dismroot!"=="dism.exe" (
set _ADK=1
set "showdism=%dismroot%"
set _dism2="%dismroot%" /English /NoRestart /ScratchDir
set "dsv=!dismroot:\=\\!"
call :DismVer
) else (
set "dsv=%SysPath%\dism.exe"
set "dsv=!dsv:\=\\!"
call :DismVer
)
set _drv=%~d0
set _ntf=NTFS
if /i not "%_drv%"=="%SystemDrive%" if %_cwmi% equ 1 for /f "tokens=2 delims==" %%# in ('"wmic volume where DriveLetter='%_drv%' get FileSystem /value"') do set "_ntf=%%#"
if /i not "%_drv%"=="%SystemDrive%" if %_cwmi% equ 0 for /f %%# in ('%_psc% "(([WMISEARCHER]'Select * from Win32_Volume where DriveLetter=\"%_drv%\"').Get()).FileSystem"') do set "_ntf=%%#"
if /i not "%_ntf%"=="NTFS" set _drv=%SystemDrive%
if "%_cabdir:~0,1%"=="\" set "_cabdir=!_cabdir:~1!"
if "%mountdir:~0,1%"=="\" set "mountdir=!mountdir:~1!"
if "%winremount:~0,1%"=="\" set "winremount=!winremount:~1!"
if not "!_cabdir:~1,1!"==":" set "_cabdir=%_drv%\!_cabdir!"
if not "!mountdir:~1,1!"==":" set "mountdir=%_drv%\!mountdir!"
if not "!winremount:~1,1!"==":" set "winremount=%_drv%\!winremount!"
if "%_cabdir:~-1%"=="\" set "_cabdir=!_cabdir:~0,-1!"
if "%_cabdir:~-1%"==":" set "_cabdir=!_cabdir!\"
if not "!_cabdir!"=="!_cabdir: =!" set "_cabdir=!_cabdir: =!"
if "%mountdir:~-1%"=="\" set "mountdir=!mountdir:~0,-1!"
if "%mountdir:~-1%"==":" set "mountdir=!mountdir!\"
if not "!mountdir!"=="!mountdir: =!" set "mountdir=!mountdir: =!"
set "mountdir=!mountdir!_%random%"
set "winremount=!winremount!_%random%"
set "_cabdir=!_cabdir!_%random%"
if exist "!_cabdir!\" (
echo.
echo ============================================================
echo Cleaning temporary scratch folder...
echo ============================================================
echo.
rmdir /s /q "!_cabdir!\" %_Nul1%
)
set _init=1

:checktarget
set isomin=0
set _fixEP=0
set _actEP=0
set _SrvEdt=0
set dvd=0
set wim=0
set offline=0
set copytarget=0
set imgcount=0
set wimfiles=0
set keep=0
set targetname=0
set peTarget=0
if not defined _all set _all=1
if %_init%==1 if "!target!"=="" if exist "*.wim" (for /f "tokens=* delims=" %%# in ('dir /b /a:-d "*.wim" ^| findstr /i /v "Windows1.*\-KB"') do set "target=!_work!\%%~nx#")
if "!target!"=="" set "target=%SystemDrive%"
if "%target:~-1%"=="\" set "target=!target:~0,-1!"
if /i "!target!"=="%SystemDrive%" (
if /i %xOS%==x86 (set arch=x86) else if /i %xOS%==amd64 (set arch=x64) else (set arch=arm64)
if %_init%==1 (goto :check) else (goto :mainmenu)
)
if /i "%target:~-4%"==".wim" (
if exist "!target!" (
  set wim=1
  for %%# in ("!target!") do set "targetname=%%~nx#"&setlocal DisableDelayedExpansion&set "targetpath=%%~dp#"&setlocal EnableDelayedExpansion
  )
) else (
if exist "!target!\sources\install.wim" set dvd=1
if exist "!target!\Windows\regedit.exe" set offline=1
)
if %offline%==0 if %wim%==0 if %dvd%==0 (if %_init%==1 (set "target=%SystemDrive%"&goto :check) else (set "MESSAGE=Specified location is not valid"&goto :E_Target))
if %offline%==1 (
dir /b /ad "!target!\Windows\Servicing\Version\10.0.*" %_Nul3% || (
dir /b /ad "!target!\Windows\Servicing\Version\11.0.*" %_Nul3% || (set "MESSAGE=Detected target offline image is not Windows NT 10.0"&goto :E_Target)
)
for /f "tokens=3 delims=." %%# in ('dir /b /ad "!target!\Windows\Servicing\Version\1*"') do set _build=%%#
set "mountdir=!target!"
set arch=x86
if exist "!target!\Windows\Servicing\Packages\*~amd64~~*.mum" set arch=x64
if exist "!target!\Windows\Servicing\Packages\*~arm64~~*.mum" set arch=arm64
dir /b /s "!target!\Windows\Servicing\Version\amd64_installed" %_Nul3% && set arch=x64
dir /b /s "!target!\Windows\Servicing\Version\arm64_installed" %_Nul3% && set arch=arm64
if exist "!target!\Windows\System32\wpeinit.exe" set peTarget=1
)
if %wim%==1 (
echo.
echo ============================================================
echo Please wait...
echo ============================================================
cd /d "!targetpath!"
dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:1 | find /i "Version : 10." %_Nul1% || (
dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:1 | find /i "Version : 11." %_Nul1% || (set "MESSAGE=Detected wim version is not Windows NT 10.0"&goto :E_Target)
)
for /f "tokens=4 delims=:. " %%# in ('dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:1 ^| find /i "Version :"') do set _build=%%#
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:1 ^| find /i "Architecture"') do set arch=%%#
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"%targetname%" ^| find /i "Index"') do set imgcount=%%#
for /L %%# in (1,1,!imgcount!) do (
  for /f "tokens=1* delims=: " %%i in ('dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:%%# ^| findstr /b /c:"Name"') do set name%%#="%%j"
  )
set "indices=*"
set wimfiles=1
dism.exe /english /get-wiminfo /wimfile:"%targetname%" /index:1 | find /i ": WindowsPE" %_Nul1% && set peTarget=1
cd /d "!_work!"
)
if %dvd%==1 (
echo.
echo ============================================================
echo Please wait...
echo ============================================================
copy /y nul "!target!\#.rw" %_Nul3% && (del /f /q "!target!\#.rw" %_Nul3%) || (set copytarget=1)
cd /d "!target!"
dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" /index:1 | find /i "Version : 10." %_Nul1% || (
dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" /index:1 | find /i "Version : 11." %_Nul1% || (set "MESSAGE=Detected install.wim version is not Windows NT 10.0"&goto :E_Target)
)
for /f "tokens=4 delims=:. " %%# in ('dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" /index:1 ^| find /i "Version :"') do set _build=%%#
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" /index:1 ^| find /i "Architecture"') do set arch=%%#
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" ^| find /i "Index"') do set imgcount=%%#
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"sources\boot.wim" ^| find /i "Index"') do set bootimg=%%#
for /L %%# in (1,1,!imgcount!) do (
  for /f "tokens=1* delims=: " %%i in ('dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" /index:%%# ^| findstr /b /c:"Name"') do set name%%#="%%j"
  )
set "targetname=install.wim"
set "indices=*"
set wimfiles=1
set peTarget=1
cd /d "!_work!"
)
if %_init%==1 (goto :check) else (goto :mainmenu)

:check
if /i "!target!"=="%SystemDrive%" (
if /i %xOS%==x86 (set arch=x86) else if /i %xOS%==amd64 (set arch=x64) else (set arch=arm64)
set _build=%winbuild%
)

:main1board
if /i not "!dismroot!"=="dism.exe" if exist "!dismroot!" goto :mainmenu
goto :checkadk

:DrvScan
set "DrvSrcALL="
set "DrvSrcOS="
set "DrvSrcPE="
if exist "!Drv_Source!\" (
cd /d "!Drv_Source!"
if exist ALL\ dir /b /s "ALL\*.inf" %_Nul3% && set "DrvSrcALL=!Drv_Source!\ALL"
if exist OS\ dir /b /s "OS\*.inf" %_Nul3% && set "DrvSrcOS=!Drv_Source!\OS"
if exist WinPE\ dir /b /s "WinPE\*.inf" %_Nul3% && set "DrvSrcPE=!Drv_Source!\WinPE"
cd /d "!_work!"
)
goto :eof

:mainboard
if %winbuild% lss 10240 if %_ADK% equ 0 (%_Goto%)
if "!target!"=="" (%_Goto%)
if /i "!target!"=="%SystemDrive%" (%_Goto%)
if "!_cabdir!"=="" (%_Goto%)
if "!mountdir!"=="" (%_Goto%)
call :DrvScan
if not defined DrvSrcALL if not defined DrvSrcOS if not defined DrvSrcPE (
echo.
echo ============================================================
echo ERROR: No drivers ^(.inf^) found in "!Drv_Source!"
echo Place extracted drivers in ALL, OS, or WinPE subfolders.
echo ============================================================
echo.
echo Press any key to continue...
%_Pause%
%_Goto%
)
set dismtarget=/image:"!mountdir!"

:main2board
@cls
echo ============================================================
echo Running Driver Injector
echo ============================================================
if not exist "%_dLog%\" mkdir "%_dLog%" %_Nul3%
del /f /q %_dLog%\Drv*.log %_Nul3%
if not exist "%SystemRoot%\temp\" mkdir "%SystemRoot%\temp" %_Nul3%
if not exist "!_cabdir!\" mkdir "!_cabdir!" %_Nul3%
set _bit=%arch%
if /i %arch%==arm64 set _bit=arm
if /i %arch%==x86 (set efifile=bootia32.efi&set sss=x86) else if /i %arch%==x64 (set efifile=bootx64.efi&set sss=amd64) else (set efifile=bootaa64.efi&set sss=arm64)
set "isover="
set "isomaj="
set "isolab="
set "uupver="
set "uupmaj="
set "uupmin="
set "uuplab="
set "isodate="
if %wimfiles% equ 0 (
set WinRE=0
)
if %dvd%==0 (
set wim2esd=0
set ISO=0
set Delete_Source=0
)
for %%# in (
UseWimlib
wim2esd
ISO
Delete_Source
) do (
if !%%#! neq 0 set _configured=1
)
if /i not "!dismroot!"=="dism.exe" set _configured=1
if %_configured% equ 1 (
echo.
echo ============================================================
echo Configured Options...
echo ============================================================
echo.
  echo Drv_Source: "!Drv_Source!"
  if defined DrvSrcALL echo   - ALL
  if defined DrvSrcOS echo   - OS
  if defined DrvSrcPE echo   - WinPE
  if %UseWimlib% neq 0 if %_wlib% equ 1 echo UseWimlib
  if %dvd%==1 (
  if %wim2esd% neq 0 echo wim2esd
  if %ISO% neq 0 echo ISO
  if %Delete_Source% neq 0 echo Delete_Source
  )
  if /i not "!DismRoot!"=="dism.exe" echo DismRoot
)
if %dvd%==1 if %copytarget%==1 (
echo.
echo ============================================================
echo Copying DVD Drive contents to work directory...
echo ============================================================
if exist "!_work!\DVD10UI\" rmdir /s /q "!_work!\DVD10UI\" %_Nul1%
robocopy "!target!" "!_work!\DVD10UI" /E /A-:R >nul
set "target=!_work!\DVD10UI"
)
if %offline%==1 goto :igoffline
if %wim%==1 goto :igwim
if %dvd%==1 goto :igdvd
goto :fin

:igoffline
set "mumtarget=!mountdir!"
call :doDrv
goto :fin

:igwim
if %peTarget% equ 1 if not defined DrvSrcALL if not defined DrvSrcPE (
echo.
echo No WinPE or ALL drivers found for "%targetname%".
goto :fin
)
if %peTarget% equ 0 if not defined DrvSrcALL if not defined DrvSrcOS (
if %winre% equ 0 (echo.&echo No OS or ALL drivers found for "%targetname%".&goto :fin)
if not defined DrvSrcPE (echo.&echo No drivers applicable to "%targetname%" or WinRE.&goto :fin)
)
if "%indices%"=="*" set "indices="&for /L %%# in (1,1,!imgcount!) do set "indices=!indices! %%#"
call :mount "%targetname%"
if /i not "%targetname%"=="winre.wim" (if exist "!_work!\winre.wim" del /f /q "!_work!\winre.wim" %_Nul1%)
goto :fin

:igdvd
set _doinst=0
if defined DrvSrcALL set _doinst=1
if defined DrvSrcOS set _doinst=1
if %winre%==1 if defined DrvSrcPE set _doinst=1
if %_doinst%==1 (
if "%indices%"=="*" set "indices="&for /L %%# in (1,1,!imgcount!) do set "indices=!indices! %%#"
call :mount sources\install.wim
if exist "!_work!\winre.wim" del /f /q "!_work!\winre.wim" %_Nul1%
)
if defined DrvSrcALL (set _doboot=1) else if defined DrvSrcPE (set _doboot=1) else (set _doboot=0)
if %_doboot%==1 (
set keep=0&set imgcount=%bootimg%&set "indices="&for /L %%# in (1,1,!imgcount!) do set "indices=!indices! %%#"
call :mount sources\boot.wim
)
:dvdproceed
if %wim2esd%==0 goto :fin
echo.
echo ============================================================
echo Converting install.wim to install.esd ...
echo ============================================================
cd /d "!target!"
for /f "tokens=2 delims=: " %%# in ('dism.exe /english /get-wiminfo /wimfile:"sources\install.wim" ^| find /i "Index"') do set imgcount=%%#
if %_wlib% equ 1 (
echo.
!_wimlib! export sources\install.wim all sources\install.esd --compress=LZMS --solid
call set errcode=!errorlevel!
) else (
if %_all% equ 0 for /L %%# in (1,1,%imgcount%) do %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:sources\install.wim /SourceIndex:%%# /DestinationImageFile:sources\install.esd /Compress:Recovery
if %_all% equ 1 %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:sources\install.wim /All /DestinationImageFile:sources\install.esd /Compress:Recovery
call set errcode=!errorlevel!
)
if %errcode% equ 0 (if exist "sources\install.esd" del /f /q sources\install.wim %_Nul1%) else (del /f /q sources\install.esd %_Nul3%)
cd /d "!_work!"
goto :fin

:mount
set "_wimfile=%~1"
if %wim%==1 set "_wimpath=!targetpath!"
if %dvd%==1 set "_wimpath=!target!"
if exist "!mountdir!\" rmdir /s /q "!mountdir!\" %_Nul1%
if not exist "!mountdir!\" mkdir "!mountdir!"
set _anychange=0
for %%# in (%indices%) do (
set _changed=0
echo.
echo ============================================================
echo Mounting %_wimfile% - index %%#/%imgcount%
echo ============================================================
cd /d "!_wimpath!"
%_dism2%:"!_cabdir!" /Mount-Wim /Wimfile:%_wimfile% /Index:%%# /MountDir:"!mountdir!"
if !errorlevel! neq 0 goto :E_MOUNT
cd /d "!_cabdir!"
if %dvd%==1 (
if not defined isolab if not exist "!mountdir!\Windows\System32\wpeinit.exe" (
if %_build% geq 15063 (call :detectLab isolab) else (call :legacyLab isolab)
)
if not defined isomaj (
for /f "tokens=6,7 delims=_." %%i in ('dir /b /a:-d /od "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-windows-coreos-revision*.manifest"') do (set isover=%%i.%%j&set isomaj=%%i&set isomin=%%j)
if %_build% geq 15063 (call :detectRev)
)
if %_actEP% equ 0 if exist "!mountdir!\Windows\Servicing\Packages\microsoft-windows-*enablement-package~*.mum" if not exist "!mountdir!\Windows\System32\wpeinit.exe" call :detectEP
if exist "!mountdir!\Windows\Servicing\Packages\Microsoft-Windows-Server*Edition~*.mum" set _SrvEdt=1
)
call :doDrv
if exist "!mountdir!\Windows\System32\Recovery\winre.wim" (
attrib -S -H -I "!mountdir!\Windows\System32\Recovery\winre.wim" %_Nul3%
if %winre%==1 if not exist "!_work!\winre.wim" call :winre
)
if exist "!mountdir!\Windows\System32\Recovery\winre.wim" if exist "!_work!\winre.wim" (
echo.
echo ============================================================
echo Adding updated winre.wim ...
echo ============================================================
echo.
copy /y "!_work!\winre.wim" "!mountdir!\Windows\System32\Recovery\"
set _changed=1
set _anychange=1
)
echo.
echo ============================================================
echo Unmounting %_wimfile% - index %%#/%imgcount%
echo ============================================================
if !_changed! equ 0 (
%_dism2%:"!_cabdir!" /Unmount-Wim /MountDir:"!mountdir!" /Discard
) else (
%_dism2%:"!_cabdir!" /Unmount-Wim /MountDir:"!mountdir!" /Commit
)
if !errorlevel! neq 0 goto :E_MOUNT
)
if %_anychange% equ 0 if %keep%==0 goto :eof
if %keep%==0 if %wim2esd%==1 if %dvd%==1 if /i "%_wimfile%"=="sources\install.wim" goto :eof
echo.
echo ============================================================
echo Rebuilding %_wimfile% ...
echo ============================================================
cd /d "!_wimpath!"
if %keep%==1 for %%# in (%indices%) do (
if %_wlib% equ 1 (
    echo.
    !_wimlib! export %_wimfile% %%# temp.wim --compress=LZX
    call set errcode=!errorlevel!
  ) else (
    %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:%_wimfile% /SourceIndex:%%# /DestinationImageFile:temp.wim
    call set errcode=!errorlevel!
  )
)
if %keep%==0 (
if %_wlib% equ 1 (
    echo.
    !_wimlib! optimize %_wimfile%
    call set errcode=!errorlevel!
  ) else (
    if %_all% equ 0 for /L %%# in (1,1,%imgcount%) do %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:%_wimfile% /SourceIndex:%%# /DestinationImageFile:temp.wim
    if %_all% equ 1 %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:%_wimfile% /All /DestinationImageFile:temp.wim
    call set errcode=!errorlevel!
  )
)
if %errcode% equ 0 (if exist "temp.wim" move /y temp.wim %_wimfile% %_Nul1%) else (del /f /q temp.wim %_Nul3%)
cd /d "!_cabdir!"
goto :eof

:detectEP
set uupmaj=
set _actEP=1
if %_fixEP% equ 0 (
call :EKB1 "!mountdir!\Windows\Servicing\Packages" _actEP 1
call :EKB2 "!mountdir!\Windows\Servicing\Packages"
)
set "wnt=%_Pkt%_10"
if exist "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-updatetargeting-*os_%_Pkt%_11.*.manifest" set "wnt=%_Pkt%_11"
if exist "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-updatetargeting-*os_%_Pkt%_12.*.manifest" set "wnt=%_Pkt%_12"
if exist "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-updatetargeting-*os_%wnt%.%_fixEP%*.manifest" (
for /f "tokens=5-7 delims=_." %%I in ('dir /b /a:-d /od "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-updatetargeting-*os_%wnt%.%_fixEP%*.manifest"') do (set uupver=%%I.%%K&set uupmaj=%%I&set uupmin=%%K)
if %_fixEP% equ 0 for /f "tokens=5-7 delims=_." %%I in ('dir /b /a:-d /od "!mountdir!\Windows\WinSxS\Manifests\%sss%_microsoft-updatetargeting-*os_%wnt%.%_fixEP%*.manifest"') do (set uupver=%%J.%%K&set uupmaj=%%J&set uupmin=%%K)
)
if not defined uupmaj goto :eof
if not defined uuplab (if defined isolab (set "uuplab=%isolab%") else (call :detectLab uuplab))
call :fixLab %uupmaj% %uuplab% uuplab
goto :eof

:EKB1
if not exist "%~1\microsoft-windows-*enablement-package~*.mum" goto :eof
set "%2=%3"
if exist "%~1\Microsoft-Windows-1909Enablement-Package~*.mum" set "_fixEP=18363"
if exist "%~1\Microsoft-Windows-20H2Enablement-Package~*.mum" set "_fixEP=19042"
if exist "%~1\Microsoft-Windows-21H1Enablement-Package~*.mum" set "_fixEP=19043"
if exist "%~1\Microsoft-Windows-21H2Enablement-Package~*.mum" set "_fixEP=19044"
if exist "%~1\Microsoft-Windows-22H2Enablement-Package~*.mum" set "_fixEP=19045"
if exist "%~1\Microsoft-Windows-ASOSFe22H2Enablement-Package~*.mum" set "_fixEP=20349"
if exist "%~1\Microsoft-Windows-SV*Enablement-Package~*.mum" set "_fixEP=%_fixSV%"
if exist "%~1\Microsoft-Windows-SV2Moment*Enablement-Package~*.mum" for /f "tokens=3 delims=-" %%a in ('dir /b /a:-d /od "%~1\Microsoft-Windows-SV2Moment*Enablement-Package~*.mum"') do (
  for /f "tokens=3 delims=eEtT" %%i in ('echo %%a') do (
    set /a _fixSV=%_build%+%%i
    set /a _fixEP=%_build%+%%i
  )
)
goto :eof

:EKB2
if not exist "%~1\microsoft-windows-*enablement-package~*.mum" goto :eof
if exist "%~1\Microsoft-Windows-SV2Moment4Enablement-Package~*.mum" set "_fixSV=22631"&set "_fixEP=22631"
if exist "%~1\Microsoft-Windows-23H2Enablement-Package~*.mum" set "_fixSV=22631"&set "_fixEP=22631"
if exist "%~1\Microsoft-Windows-SV2BetaEnablement-Package~*.mum" set "_fixSV=22635"&set "_fixEP=22635"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-Beta-Version-Enablement-Package~*.mum" set "_fixSV=26120"&set "_fixEP=26120"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-26200-Version-Enablement-Package~*.mum" set "_fixSV=26200"&set "_fixEP=26200"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-26220-Version-Enablement-Package~*.mum" set "_fixSV=26220"&set "_fixEP=26220"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-26300-Version-Enablement-Package~*.mum" set "_fixSV=26300"&set "_fixEP=26300"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-26320-Version-Enablement-Package~*.mum" set "_fixSV=26320"&set "_fixEP=26320"
if exist "%~1\Microsoft-Windows-Ge-Client-Server-26340-Version-Enablement-Package~*.mum" set "_fixSV=26340"&set "_fixEP=26340"
if exist "%~1\Microsoft-Windows-Client-Br-28020-Version-Enablement-Package~*.mum" set "_fixSV=28020"&set "_fixEP=28020"
if exist "%~1\Microsoft-Windows-Client-Br-28100-Version-Enablement-Package~*.mum" set "_fixSV=28100"&set "_fixEP=28100"
if exist "%~1\Microsoft-Windows-Client-Br-28120-Version-Enablement-Package~*.mum" set "_fixSV=28120"&set "_fixEP=28120"
if exist "%~1\Microsoft-Windows-Client-Br-28200-Version-Enablement-Package~*.mum" set "_fixSV=28200"&set "_fixEP=28200"
if exist "%~1\Microsoft-Windows-Client-Br-28220-Version-Enablement-Package~*.mum" set "_fixSV=28220"&set "_fixEP=28220"
goto :eof

:fixLab
set "_tl=%2"
if %1==18363 if /i "%_tl:~0,4%"=="19h1" set _tl=19h2%_tl:~4%
if %1==19042 if /i "%_tl:~0,2%"=="vb" set _tl=20h2%_tl:~2%
if %1==19043 if /i "%_tl:~0,2%"=="vb" set _tl=21h1%_tl:~2%
if %1==19044 if /i "%_tl:~0,2%"=="vb" set _tl=21h2%_tl:~2%
if %1==19045 if /i "%_tl:~0,2%"=="vb" set _tl=22h2%_tl:~2%
if %1==20349 if /i "%_tl:~0,2%"=="fe" set _tl=22h2%_tl:~2%
if %1==22631 if /i "%_tl:~0,2%"=="ni" (echo %_tl% | find /i "beta" %_Nul1% || set _tl=23h2_ni%_tl:~2%)
if %1==26200 if /i "%_tl:~0,2%"=="ge" (echo %_tl% | findstr /i /r "beta prerelease" %_Nul1% || set _tl=25h2_ge%_tl:~2%)
if %1==26300 if /i "%_tl:~0,2%"=="ge" (echo %_tl% | findstr /i /r "beta prerelease" %_Nul1% || set _tl=26h2_ge%_tl:~2%)
set "%3=%_tl%"
goto :eof

:detectRev
set _fixEP=0
set /a _fixSV=%_build%+1
set "_tikey=HKLM\uiSOFTWARE\Microsoft\Windows NT\CurrentVersion\Update\TargetingInfo\Installed"
reg.exe load HKLM\uiSOFTWARE "!mountdir!\Windows\system32\config\SOFTWARE" %_Nul1%
for /f "tokens=* delims=" %%# in ('reg.exe query "%_tikey%" ^| findstr /i /r "Client\.OS Server\.OS WNC\.OS WCOSDevice"') do set "_oskey=%%#"
for /f "skip=2 tokens=5,6 delims=. " %%A in ('reg.exe query "%_oskey%" /v Version') do if %%A gtr !isomaj! (
  set isover=%%A.%%B
  set isomaj=%%A
  set isomin=%%B
  set "_fixSV=!isomaj!"&set "_fixEP=!isomaj!"
  for /f "skip=2 tokens=2*" %%I in ('reg.exe query "%_oskey%" /v Branch') do set "isolab=%%J"
  call :fixLab !isomaj! !isolab! isolab
)
reg.exe save HKLM\uiSOFTWARE "!mountdir!\Windows\System32\Config\SOFTWARE2" /y %_Nul1%
reg.exe unload HKLM\uiSOFTWARE %_Nul1%
move /y "!mountdir!\Windows\System32\Config\SOFTWARE2" "!mountdir!\Windows\System32\Config\SOFTWARE" %_Nul1%
goto :eof

:detectLab
set "_tikey=HKLM\uiSOFTWARE\Microsoft\Windows NT\CurrentVersion\Update\TargetingInfo\Installed"
reg.exe load HKLM\uiSOFTWARE "!mountdir!\Windows\system32\config\SOFTWARE" %_Nul1%
for /f "tokens=* delims=" %%# in ('reg.exe query "%_tikey%" ^| findstr /i /r "Client\.OS Server\.OS WNC\.OS WCOSDevice"') do set "_oskey=%%#"
for /f "skip=2 tokens=2*" %%A in ('reg.exe query "%_oskey%" /v Branch') do set "%1=%%B"
reg.exe save HKLM\uiSOFTWARE "!mountdir!\Windows\System32\Config\SOFTWARE2" /y %_Nul1%
reg.exe unload HKLM\uiSOFTWARE %_Nul1%
move /y "!mountdir!\Windows\System32\Config\SOFTWARE2" "!mountdir!\Windows\System32\Config\SOFTWARE" %_Nul1%
goto :eof

:legacyLab
for /f "tokens=5 delims=.( " %%# in ('%_psc% "(gi '!mountdir!\Windows\system32\ntoskrnl.exe').VersionInfo.FileVersion" %_Nul6%') do set "%1=%%#"
goto :eof

:winre
  if not defined DrvSrcALL if not defined DrvSrcPE goto :eof
  echo.
  echo ============================================================
  echo Updating winre.wim ...
  echo ============================================================
  if exist "!winremount!\" rmdir /s /q "!winremount!\" %_Nul1%
  if not exist "!winremount!\" mkdir "!winremount!"
  copy /y "!mountdir!\Windows\System32\Recovery\winre.wim" "!_work!\winre.wim" %_Nul1%
  cd /d "!_work!"
  %_dism2%:"!_cabdir!" /Mount-Wim /Wimfile:winre.wim /Index:1 /MountDir:"!winremount!"
  if %errorlevel% neq 0 goto :E_MOUNT
  cd /d "!_cabdir!"
  set dismtarget=/image:"!winremount!"
  call :reDrv
  %_dism2%:"!_cabdir!" /Unmount-Wim /MountDir:"!winremount!" /Commit
  if !errorlevel! neq 0 goto :E_MOUNT
  cd /d "!_work!"
  if %_wlib% equ 1 (
    echo.
    !_wimlib! optimize winre.wim
  ) else (
    %_dism2%:"!_cabdir!" /Export-Image /SourceImageFile:winre.wim /SourceIndex:1 /DestinationImageFile:temp.wim
  )
  if exist "temp.wim" move /y temp.wim winre.wim %_Nul1%
  cd /d "!_cabdir!"
  set dismtarget=/image:"!mountdir!"
goto :eof

:doDrv
if exist "!mountdir!\Windows\System32\wpeinit.exe" (
if not defined DrvSrcALL if not defined DrvSrcPE goto :eof
) else (
if not defined DrvSrcALL if not defined DrvSrcOS goto :eof
)
echo.
echo ============================================================
echo Adding drivers...
echo ============================================================
if exist "!mountdir!\Windows\System32\wpeinit.exe" (
if defined DrvSrcALL %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvWinPE.log" /Add-Driver /Driver:"!DrvSrcALL!" /Recurse
if defined DrvSrcPE %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvWinPE.log" /Add-Driver /Driver:"!DrvSrcPE!" /Recurse
) else (
if defined DrvSrcALL %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvOS.log" /Add-Driver /Driver:"!DrvSrcALL!" /Recurse
if defined DrvSrcOS %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvOS.log" /Add-Driver /Driver:"!DrvSrcOS!" /Recurse
)
set _changed=1
set _anychange=1
goto :eof

:reDrv
if not defined DrvSrcALL if not defined DrvSrcPE goto :eof
echo.
echo ============================================================
echo Adding drivers to winre.wim...
echo ============================================================
if defined DrvSrcALL %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvWinRE.log" /Add-Driver /Driver:"!DrvSrcALL!" /Recurse
if defined DrvSrcPE %_dism2%:"!_cabdir!" %dismtarget% /LogPath:"%_dLog%\DrvWinRE.log" /Add-Driver /Driver:"!DrvSrcPE!" /Recurse
goto :eof

:E_Target
echo.
echo ============================================================
echo ERROR: %MESSAGE%
echo ============================================================
echo.
echo Press any key to continue...
%_Pause%
set "target=%SystemDrive%"
%_Goto%

:E_MOUNT
if exist "!_cabdir!\" rmdir /s /q "!_cabdir!\" %_Nul1%
dism.exe /Image:"!winremount!" /LogPath:"%_dLog%\DismNUL.log" /Get-Packages %_Null%
dism.exe /Image:"!mountdir!" /LogPath:"%_dLog%\DismNUL.log" /Get-Packages %_Null%
dism.exe /Unmount-Wim /MountDir:"!winremount!" /Discard %_Nul3%
dism.exe /Unmount-Wim /MountDir:"!mountdir!" /Discard
dism.exe /Cleanup-Mountpoints %_Nul3%
dism.exe /Cleanup-Wim %_Nul3%
if %wimfiles% equ 1 (if exist "!mountdir!\" if not exist "!mountdir!\Windows\" rmdir /s /q "!mountdir!\" %_Nul3%)
if exist "!winremount!\" if not exist "!winremount!\Windows\" rmdir /s /q "!winremount!\" %_Nul3%
if exist "!_work!\winre.wim" del /f /q "!_work!\winre.wim" %_Nul3%
echo.
echo ============================================================
echo ERROR: Could not mount or unmount WIM image
echo ============================================================
if %_Debug% neq 0 goto :EndDebug
echo.
echo Press 9 or q to exit.
choice /c 9Q /n
if errorlevel 1 (exit) else (rem.)

:E_Admin
echo %_err%
echo This script require administrator privileges.
echo To do so, right click on this script and select 'Run as administrator'
goto :E_Exit

:E_PWS
echo %_err%
echo Windows PowerShell is not detected or not working correctly.
echo It is required for this script to work.
goto :E_Exit

:checkadk
set regKeyPathFound=1
set wowRegKeyPathFound=1
reg.exe query "HKLM\Software\Wow6432Node\Microsoft\Windows Kits\Installed Roots" /v KitsRoot10 %_Nul3% || set wowRegKeyPathFound=0
reg.exe query "HKLM\Software\Microsoft\Windows Kits\Installed Roots" /v KitsRoot10 %_Nul3% || set regKeyPathFound=0
if %wowRegKeyPathFound% equ 0 (
  if %regKeyPathFound% equ 0 (
    goto :mainmenu
  ) else (
    set regKeyPath=HKLM\Software\Microsoft\Windows Kits\Installed Roots
  )
) else (
    set regKeyPath=HKLM\Software\Wow6432Node\Microsoft\Windows Kits\Installed Roots
)
for /f "skip=2 tokens=2*" %%i in ('reg.exe query "%regKeyPath%" /v KitsRoot10') do set "KitsRoot=%%j"
set "DandIRoot=%KitsRoot%Assessment and Deployment Kit\Deployment Tools"
if exist "%DandIRoot%\%xOS%\DISM\dism.exe" (
set _ADK=1
set "showdism=Windows NT 10.0 ADK"
set "Path=%DandIRoot%\%xOS%\DISM;%SysPath%;%SystemRoot%;%SysPath%\Wbem;%SysPath%\WindowsPowerShell\v1.0\"
set "dsv=%DandIRoot%\%xOS%\DISM\dism.exe"
set "dsv=!dsv:\=\\!"
call :DismVer
)
if exist "%DandIRoot%\%xOS%\Oscdimg\oscdimg.exe" (
set "_oscdimg=%DandIRoot%\%xOS%\Oscdimg\oscdimg.exe"
)
goto :mainmenu

:DismVer
set "dsmver=10240"
if %_cwmi% equ 1 for /f "tokens=4 delims==." %%# in ('wmic datafile where "name='!dsv!'" get Version /value') do set "dsmver=%%#"
if %_cwmi% equ 0 for /f "tokens=3 delims=." %%# in ('%_psc% "([WMI]'CIM_DataFile.Name=''!dsv!''').Version"') do set "dsmver=%%#"
set _all=1
if %dsmver% geq 25115 set _all=0
exit /b

:targetmenu
@cls
set _pp=
echo ============================================================
echo Enter the path for one of supported targets:
echo - Distribution ^(extracted folder, mounted iso/dvd/usb drive^)
echo - WIM file ^(not mounted^)
echo - Mounted directory, offline image drive letter
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
set "_pp=%_pp:"=%"
if "%_pp:~-1%"=="\" set "_pp=!_pp:~0,-1!"
set "target=!_pp!"
set _init=0
goto :checktarget

:drvmenu
@cls
set _pp=
echo ============================================================
echo Enter the Drivers root folder path
echo ^(must contain ALL, OS, and/or WinPE subfolders with .inf files^)
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
set "_pp=%_pp:"=%"
if "%_pp:~-1%"=="\" set "_pp=!_pp:~0,-1!"
if not exist "!_pp!\" (echo.&echo ERROR: Specified location is not valid&pause&goto :drvmenu)
set "Drv_Source=!_pp!"
call :DrvScan
goto :mainmenu

:dismmenu
@cls
set _pp=
echo.
echo If current OS is lower than Windows NT 10.0
echo you must install Windows ADK
echo or specify a manual Windows NT 10.0 dism.exe for integration
echo you can select dism.exe located in the distribution "sources" folder
echo.
echo.
echo Enter the full path for dism.exe
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
set "_pp=%_pp:"=%"
if not exist "!_pp!" (echo.&echo ERROR: DISM path not found&pause&goto :dismmenu)
set "dsv=!_pp:\=\\!"
call :DismVer
if %dsmver% lss 10240 (echo.&echo ERROR: DISM version is lower than 10.0.10240.16384&pause&goto :dismmenu)
set "dismroot=%_pp%"
set "showdism=%_pp%"
set _dism2="%_pp%" /English /NoRestart /ScratchDir
set _ADK=1
goto :mainmenu

:extractmenu
@cls
set _pp=
echo ============================================================
echo Enter the directory path for temporary scratch files
echo make sure the drive has enough free space
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
set "_pp=%_pp:"=%"
set "_pp=%_pp: =%"
if "%_pp:~-1%"=="\" set "_pp=!_pp:~0,-1!"
if "%_pp:~-1%"==":" set "_pp=!_pp!\"
set "_cabdir=!_pp!_%random%"
goto :mainmenu

:mountmenu
@cls
set _pp=
echo ============================================================
echo Enter the directory path for mounting install.wim
echo make sure the drive has enough free space ^(at least 10 GB^)
echo it must be on NTFS formatted partition
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
set "_pp=%_pp:"=%"
set "_pp=%_pp: =%"
if "%_pp:~-1%"=="\" set "_pp=!_pp:~0,-1!"
if "%_pp:~-1%"==":" set "_pp=!_pp!\"
set "mountdir=!_pp!_%random%"
goto :mainmenu

:indexmenu
@cls
set _pp=
echo ============================================================
for /L %%# in (1,1,%imgcount%) do (
echo. %%#. !name%%#!
)
echo.
echo ============================================================
echo Enter indexes numbers to update separated with space^(s^)
echo Enter * to select all indexes
echo examples: 1 3 4 or 5 1 or *
echo.
echo or just press 'Enter' to return to options menu
echo ============================================================
echo.
set /p _pp=
if not defined _pp goto :mainmenu
if "%_pp%"=="*" set "indices=%_pp%"&set keep=0&goto :mainmenu
for %%# in (%_pp%) do (
if %%# gtr %imgcount% (echo.&echo %%# is higher than available indexes&pause&goto :indexmenu)
if %%# equ 0 (echo.&echo 0 is not a valid index&pause&goto :indexmenu)
)
set "indices=%_pp%"
set keep=1
goto :mainmenu

:mainmenu
call :DrvScan
set "_drvfnd="
if defined DrvSrcALL set "_drvfnd=!_drvfnd! ALL"
if defined DrvSrcOS set "_drvfnd=!_drvfnd! OS"
if defined DrvSrcPE set "_drvfnd=!_drvfnd! WinPE"
if not defined _drvfnd set "_drvfnd= NONE FOUND"
@cls
echo ===================== Driver Injector ======================
if /i "!target!"=="%SystemDrive%" (
echo [1] Select offline target
) else (
if /i "!target!"=="" (echo [1] Select offline target) else (echo [1] Target ^(%arch%^): "!target!")
)
echo.
echo [2] Drivers ^(!_drvfnd:~1!^): "!Drv_Source!"
echo.
if %winbuild% lss 10240 (
if %_ADK% equ 0 (echo [3] Select Windows NT 10.0 dism.exe) else (echo [3] DISM: "!showdism!")
) else (
echo [3] DISM: "!showdism!"
)
echo.
if defined _wimlib (
if %UseWimlib%==1 (echo [4] Use wimlib-imagex: YES) else (echo [4] Use wimlib-imagex: NO)
) else (
echo [4] Use wimlib-imagex: NOT FOUND
)
if %dvd%==1 (
echo.
if %wim2esd%==1 (echo [5] Convert install.wim to install.esd: YES) else (echo [5] Convert install.wim to install.esd: NO)
echo.
if %ISO%==1 (echo [6] Create ISO: YES) else (echo [6] Create ISO: NO)
)
if %wimfiles%==1 (
if %imgcount% gtr 1 (
echo.
if "%indices%"=="*" echo [8] %targetname% selected indexes: ALL ^(%imgcount%^)
if not "%indices%"=="*" (if %keep%==1 (echo [8] %targetname% selected indexes: %indices% / [K] Keep indexes: Selected) else (if %keep%==0 echo [8] %targetname% selected indexes: %indices% / [K] Keep indexes: ALL))
)
echo.
echo [M] Mount Directory: "!mountdir!"
)
echo.
echo [E] Scratch Directory: "!_cabdir!"
echo.
echo ============================================================
choice /c 123456890KEM /n /m "Change a menu option, press 0 to start the process, or 9 to exit: "
if errorlevel 12 goto :mountmenu
if errorlevel 11 goto :extractmenu
if errorlevel 10 (if %wimfiles%==1 if %imgcount% gtr 1 (if %keep%==1 (set keep=0) else (set keep=1)))&goto :mainmenu
if errorlevel 9 goto :mainboard
if errorlevel 8 goto :eof
if errorlevel 7 (if %wimfiles%==1 if %imgcount% gtr 1 goto :indexmenu)&goto :mainmenu
if errorlevel 6 (if %dvd%==1 (if %ISO%==1 (set ISO=0) else (set ISO=1)))&goto :mainmenu
if errorlevel 5 (if %dvd%==1 (if %wim2esd%==1 (set wim2esd=0) else (set wim2esd=1)))&goto :mainmenu
if errorlevel 4 (if defined _wimlib (if %UseWimlib%==1 (set UseWimlib=0&set _wlib=0) else (set UseWimlib=1&set _wlib=1)))&goto :mainmenu
if errorlevel 3 goto :dismmenu
if errorlevel 2 goto :drvmenu
if errorlevel 1 goto :targetmenu
goto :mainmenu

:ISO
set imapi=0
if not exist "!_oscdimg!" if not exist "!_work!\oscdimg.exe" if not exist "!_work!\bin\oscdimg.exe" if not exist "!_work!\cdimage.exe" if not exist "!_work!\bin\cdimage.exe" (
if /i %xOS%==amd64 (if not exist "!_work!\bin\bin64\oscdimg.exe" if not exist "!_work!\bin\bin64\cdimage.exe" set imapi=1) else (set imapi=1)
)
if %imapi%==1 if %_pwsh% equ 0 goto :eof
set "isodir=!_work!"
if defined uupmaj if %_actEP% neq 0 if defined isomaj if %isomaj% leq %uupmaj% (
set isover=%uupver%
set isolab=%uuplab%
)
if defined isomin if not "%isomin%"=="0" call :DATEISO
if %_cwmi% equ 1 for /f "tokens=2 delims==." %%# in ('wmic os get localdatetime /value') do set "_date=%%#"
if %_cwmi% equ 0 for /f "tokens=1 delims=." %%# in ('%_psc% "([WMI]'Win32_OperatingSystem=@').LocalDateTime"') do set "_date=%%#"
if not defined _date set "_date=000000000000"
if not defined isodate set "isodate=%_date:~2,6%-%_date:~8,4%"
if defined isolab for %%# in (A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q,R,S,T,U,V,W,X,Y,Z) do (
set isolab=!isolab:%%#=%%#!
)
set _label=%isover%.%isodate%.%isolab%
if %_SrvEdt% equ 1 (set _label=%_label%_SERVER) else (set _label=%_label%_CLIENT)
set "_target_img="
for %%# in (wim esd swm) do if not defined _target_img if exist "!target!\sources\install.%%#" set "_target_img=!target!\sources\install.%%#"
if not defined _target_img if exist "!target!\install.wim" set "_target_img=!target!\install.wim"
if not defined _target_img if exist "!target!\install.esd" set "_target_img=!target!\install.esd"
if not defined _target_img if exist "!target!\install.swm" set "_target_img=!target!\install.swm"
if not defined _target_img if exist "sources\install.wim" set "_target_img=sources\install.wim"
if not defined _target_img if exist "sources\install.esd" set "_target_img=sources\install.esd"
if not defined _target_img if exist "sources\install.swm" set "_target_img=sources\install.swm"
if not defined _target_img if exist "!_work!\DVD10UI\sources\install.wim" set "_target_img=!_work!\DVD10UI\sources\install.wim"
if not defined _target_img if exist "!_work!\DVD10UI\sources\install.esd" set "_target_img=!_work!\DVD10UI\sources\install.esd"
if not defined _target_img if exist "!_work!\DVD10UI\sources\install.swm" set "_target_img=!_work!\DVD10UI\sources\install.swm"
if not defined _target_img if exist "!targetpath!install.wim" set "_target_img=!targetpath!install.wim"
if not defined _target_img if exist "!targetpath!install.esd" set "_target_img=!targetpath!install.esd"
if not defined _target_img if exist "!targetname!" set "_target_img=!targetname!"

if not defined _wimlib (
    if exist "!_work!\bin\bin64\wimlib-imagex.exe" set _wimlib="!_work!\bin\bin64\wimlib-imagex.exe"
    if not defined _wimlib if exist "!_work!\bin\wimlib-imagex.exe" set _wimlib="!_work!\bin\wimlib-imagex.exe"
    if not defined _wimlib if exist "!_work!\wimlib-imagex.exe" set _wimlib="!_work!\wimlib-imagex.exe"
    if not defined _wimlib if exist "bin\bin64\wimlib-imagex.exe" set _wimlib=bin\bin64\wimlib-imagex.exe
    if not defined _wimlib if exist "bin\wimlib-imagex.exe" set _wimlib=bin\wimlib-imagex.exe
    if not defined _wimlib if exist "wimlib-imagex.exe" set _wimlib=wimlib-imagex.exe
)

set "_xml_winedt="
set "_xml_flags="
set "_xml_build="
set "_xml_spbuild="
set "_xml_lang="
set "_xml_type="
set "_xml_arch="
set "_xml_imgcount=0"

if defined _target_img if defined _wimlib (
    set "_xml_tmp=!_cabdir!\wiminfo_%random%.xml"
    if not defined _cabdir set "_xml_tmp=!_work!\wiminfo_%random%.xml"
    if not exist "!_cabdir!\" set "_xml_tmp=!_work!\wiminfo_%random%.xml"
    if exist "!_xml_tmp!" del /f /q "!_xml_tmp!" %_Nul3%

    !_wimlib! info "!_target_img!" --extract-xml "!_xml_tmp!" %_Nul3%
    if exist "!_xml_tmp!" (
        if %_pwsh% equ 1 (
            for /f "tokens=1-8" %%A in ('%_psc% "$x=[xml](Get-Content '!_xml_tmp!' -Raw); $i=@($x.WIM.IMAGE); $c=$i.Count; $f=$i[0]; $e=if($f.WINDOWS.EDITIONID){$f.WINDOWS.EDITIONID}else{'-'}; $fl=if($f.FLAGS){$f.FLAGS}else{'-'}; $b=if($f.WINDOWS.VERSION.BUILD){$f.WINDOWS.VERSION.BUILD}else{'-'}; $s=if($f.WINDOWS.VERSION.SPBUILD){$f.WINDOWS.VERSION.SPBUILD}elseif($f.WINDOWS.SERVICINGDATA.GDRUBR){$f.WINDOWS.SERVICINGDATA.GDRUBR}else{'-'}; $l=if($f.WINDOWS.LANGUAGES.DEFAULT){$f.WINDOWS.LANGUAGES.DEFAULT}elseif($f.WINDOWS.LANGUAGES.LANGUAGE){@($f.WINDOWS.LANGUAGES.LANGUAGE)[0]}else{'-'}; $t=if($f.WINDOWS.INSTALLATIONTYPE){$f.WINDOWS.INSTALLATIONTYPE}else{'-'}; $a=if($f.WINDOWS.ARCH){$f.WINDOWS.ARCH}else{'-'}; Write-Output \"$c $e $fl $b $s $l $t $a\""') do (
                set "_xml_imgcount=%%A"
                if not "%%B"=="-" set "_xml_winedt=%%B"
                if not "%%C"=="-" set "_xml_flags=%%C"
                if not "%%D"=="-" set "_xml_build=%%D"
                if not "%%E"=="-" set "_xml_spbuild=%%E"
                if not "%%F"=="-" set "_xml_lang=%%F"
                if not "%%G"=="-" set "_xml_type=%%G"
                if not "%%H"=="-" set "_xml_arch=%%H"
            )
        )
        del /f /q "!_xml_tmp!" %_Nul3%
    )
)

:: Architecture fallback
if not defined archl (
    if "!_xml_arch!"=="9" set "archl=X64"
    if "!_xml_arch!"=="0" set "archl=X86"
    if "!_xml_arch!"=="12" set "archl=A64"
)
if not defined archl (
    if /i "%arch%"=="x86" set "archl=X86"
    if /i "%arch%"=="x64" set "archl=X64"
    if /i "%arch%"=="arm64" set "archl=A64"
)
if not defined archl set "archl=X64"

:: Build determination: prefer the serviced image version, then XML
set "_chk_b="
if "!_chk_b!"=="" if not "!isomaj!"=="" set "_chk_b=!isomaj!"
if "!_chk_b!"=="" if not "!isover!"=="" for /f "tokens=1 delims=." %%a in ("!isover!") do set "_chk_b=%%a"
if "!_chk_b!"=="" if not "!_xml_build!"=="" set "_chk_b=!_xml_build!"
if "!_chk_b!"=="" set "_chk_b=!_build!"

:: Revision (UBR) determination: prefer the serviced image revision, then XML
set "_winrev="
if "!_winrev!"=="" if not "!isomin!"=="" if not "!isomin!"=="0" set "_winrev=!isomin!"
if "!_winrev!"=="" if not "!isover!"=="" for /f "tokens=2 delims=." %%a in ("!isover!") do set "_winrev=%%a"
if "!_winrev!"=="" if not "!_xml_spbuild!"=="" set "_winrev=!_xml_spbuild!"
if "!_winrev!"=="" set "_winrev=!_chk_b!"
if not defined isover set "isover=!_chk_b!.!_winrev!"

:: Windows Server vs Client determination
set "_is_srv=0"
if "!_SrvEdt!"=="1" set "_is_srv=1"
if /i "!_xml_type!"=="Server" set "_is_srv=1"
if /i "!_xml_winedt:~0,6!"=="Server" set "_is_srv=1"

set "_winver=Win10"
if %_is_srv% equ 1 (
    set "_winver=Server"
    if not "!_chk_b!"=="" (
        if !_chk_b! geq 29706 (set "_winver=Server2028") else (
            if !_chk_b! geq 26100 (set "_winver=Server2025") else (
                if !_chk_b! geq 20348 (set "_winver=Server2022") else (
                    if !_chk_b! geq 17763 (set "_winver=Server2019") else (
                        if !_chk_b! geq 14393 set "_winver=Server2016"
                    )
                )
            )
        )
    )
) else (
    if not "!_chk_b!"=="" (
        if !_chk_b! geq 22000 set "_winver=Win11"
    )
)

:: H2 feature release branch
set "_winh2="
if "!_chk_b!"=="26300" set "_winh2=26H2"
if "!_chk_b!"=="26200" set "_winh2=25H2"
if "!_chk_b!"=="26100" set "_winh2=24H2"
if "!_chk_b!"=="22631" set "_winh2=23H2"
if "!_chk_b!"=="22621" set "_winh2=22H2"
if "!_chk_b!"=="22000" set "_winh2=21H2"
if "!_chk_b!"=="19045" set "_winh2=22H2"
if "!_chk_b!"=="19044" set "_winh2=21H2"
if "!_chk_b!"=="19043" set "_winh2=21H1"
if "!_chk_b!"=="19042" set "_winh2=20H2"
if "!_chk_b!"=="19041" set "_winh2=2004"
if "!_chk_b!"=="17763" set "_winh2=1809"
if "!_chk_b!"=="14393" set "_winh2=1607"
if not defined _winh2 set "_winh2=!_chk_b!"

:: Edition determination: check MULTI first, then XML, then fallbacks
set "_winedt="
if defined _xml_imgcount (if !_xml_imgcount! gtr 1 set "_winedt=MULTI")
if "!_winedt!"=="" if not "!_xml_winedt!"=="" set "_winedt=!_xml_winedt!"
if "!_winedt!"=="" if not "!_xml_flags!"=="" set "_winedt=!_xml_flags!"
if "!_winedt!"=="" if defined _edtn set "_winedt=!_edtn!"
if "!_winedt!"=="" if defined editionid set "_winedt=!editionid!"
if "!_winedt!"=="" if defined name1 (
    echo !name1! | findstr /i "IoT" | findstr /i "Enterprise" 1>nul && (
        echo !name1! | findstr /i "LTSC" 1>nul && set "_winedt=IoTEnterpriseS" || set "_winedt=IoTEnterprise"
    )
    if "!_winedt!"=="" echo !name1! | findstr /i "Enterprise" 1>nul && (
        echo !name1! | findstr /i "LTSC" 1>nul && set "_winedt=EnterpriseS" || set "_winedt=Enterprise"
    )
    if "!_winedt!"=="" echo !name1! | findstr /i "Pro" 1>nul && set "_winedt=Professional"
    if "!_winedt!"=="" echo !name1! | findstr /i "Home" 1>nul && set "_winedt=Core"
    if "!_winedt!"=="" echo !name1! | findstr /i "Education" 1>nul && set "_winedt=Education"
)
if "!_winedt!"=="" (if %_is_srv% equ 1 (set "_winedt=Server") else (set "_winedt=CLIENT"))

:: Language determination: prefer XML lang, then sources\lang.ini, then fallbacks
set "_mui="
if exist "!target!\sources\lang.ini" call :LANGISO
set "_winlang="
if not "!_xml_lang!"=="" set "_winlang=!_xml_lang!"
if "!_winlang!"=="" if defined _mui set "_winlang=!_mui!"
if "!_winlang!"=="" if defined langid set "_winlang=!langid!"
if "!_winlang!"=="" set "_winlang=UNKNOWN"
for %%# in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "_winlang=!_winlang:%%#=%%#!"

set "isofile=!_winver!_!_winh2!_!_winedt!_!_winrev!_!_winlang!.iso"
set /a rnd=%random%
if exist "!isodir!\%isofile%" ren "!isodir!\%isofile%" "%rnd%_%isofile%"
echo.
echo ============================================================
echo Creating updated ISO file...
echo ============================================================
echo.
echo ISO Location:
echo "!isodir!"
if exist "!_oscdimg!" (set _ff="!_oscdimg!") else (
if exist "!_work!\oscdimg.exe" (set _ff="!_work!\oscdimg.exe") else if exist "!_work!\bin\oscdimg.exe" (set _ff="!_work!\bin\oscdimg.exe") else if exist "!_work!\cdimage.exe" (set _ff="!_work!\cdimage.exe") else if exist "!_work!\bin\cdimage.exe" (set _ff="!_work!\bin\cdimage.exe")
if /i %xOS%==amd64 (if exist "!_work!\bin\bin64\oscdimg.exe" (set _ff="!_work!\bin\bin64\oscdimg.exe") else if exist "!_work!\bin\bin64\cdimage.exe" (set _ff="!_work!\bin\bin64\cdimage.exe"))
)
cd /d "!target!"
set uefi=0
if /i %arch%==arm64 set uefi=1
if not exist "boot\etfsboot.com" set uefi=1
if %uefi% equ 0 (
set "_u_=0"
set "_b_=2#p0,e,b".\boot\etfsboot.com"#pEF,e,b".\efi\microsoft\boot\efisys.bin""
) else (
set "_u_=1"
set "_b_=1#pEF,e,b".\efi\microsoft\boot\efisys.bin""
)
if %imapi%==0 (
!_ff! -bootdata:%_b_% -o -m -u2 -udfver102 -l"%isover%" . "%isofile%"
) else (
call :DIR2ISO . "%isofile%" %_u_% "%isover%"
)
call set errcode=!errorlevel!
if not exist "%isofile%" set errcode=1
if %errcode% equ 0 move /y "%isofile%" "!isodir!\" %_Nul3%
cd /d "!_work!"
if %errcode% equ 0 if %delete_source% equ 1 rmdir /s /q "!target!\" %_Nul1%
if %errcode% equ 0 if exist "!_work!\DVD10UI\" rmdir /s /q "!_work!\DVD10UI\" %_Nul1%
goto :eof

:LANGISO
cd /d "!target!"
for %%a in (3 2 1) do (for /f "tokens=1 delims== " %%b in ('findstr %%a "sources\lang.ini"') do echo %%b>>"isolang.txt")
if exist "isolang.txt" for /f "usebackq tokens=1" %%a in ("isolang.txt") do (
if defined _mui (set "_mui=!_mui!_%%a") else (set "_mui=%%a")
)
if defined _mui for %%# in (A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q,R,S,T,U,V,W,X,Y,Z) do (
set _mui=!_mui:%%#=%%#!
)
del /f /q "isolang.txt" %_Nul3%
cd /d "!_work!"
goto :eof

:DATEISO
if %_pwsh% equ 0 goto :eof
copy /y "!target!\sources\setuphost.exe" %SystemRoot%\temp\ %_Nul3%
copy /y "!target!\sources\setupprep.exe" %SystemRoot%\temp\ %_Nul3%
set _svr1=0&set _svr2=0
set "_fvr1=%SystemRoot%\temp\setuphost.exe"
set "_fvr2=%SystemRoot%\temp\setupprep.exe"
set "cfvr1=!_fvr1:\=\\!"
set "cfvr2=!_fvr2:\=\\!"
if %_cwmi% equ 1 (
if exist "!_fvr1!" for /f "tokens=5 delims==." %%a in ('wmic datafile where "name='!cfvr1!'" get Version /value ^| find "="') do set /a "_svr1=%%a"
if exist "!_fvr2!" for /f "tokens=5 delims==." %%a in ('wmic datafile where "name='!cfvr2!'" get Version /value ^| find "="') do set /a "_svr2=%%a"
)
if %_cwmi% equ 0 (
if exist "!_fvr1!" for /f "tokens=4 delims=." %%a in ('%_psc% "([WMI]'CIM_DataFile.Name=''!cfvr1!''').Version"') do set /a "_svr1=%%a"
if exist "!_fvr2!" for /f "tokens=4 delims=." %%a in ('%_psc% "([WMI]'CIM_DataFile.Name=''!cfvr2!''').Version"') do set /a "_svr2=%%a"
)
if %isomin% equ %_svr1% set "_chk=!_fvr1!"&goto :prephostsetup
if %isomin% equ %_svr2% set "_chk=!_fvr2!"&goto :prephostsetup
goto :eof
:prephostsetup
for /f "tokens=6 delims=.) " %%# in ('%_psc% "(gi '!_chk!').VersionInfo.FileVersion" %_Nul6%') do set "_ddd=%%#"
del /f /q "!_fvr1!" "!_fvr2!" %_Nul3%
if not defined _ddd goto :eof
if /i "%_ddd%"=="winpbld" goto :eof
if /i "%_ddd%"=="160101" goto :eof
echo %_ddd% | findstr /i "BldB" %_Nul1% && goto :eof
set "isodate=%_ddd%"
goto :eof

:fin
if exist "!_cabdir!\" (
echo.
echo ============================================================
echo Removing temporary scratch folder...
echo ============================================================
echo.
rmdir /s /q "!_cabdir!\" %_Nul1%
)
if %wimfiles% equ 1 if exist "!mountdir!\" rmdir /s /q "!mountdir!\" %_Nul1%
if exist "!winremount!\" rmdir /s /q "!winremount!\" %_Nul1%
if %dvd%==1 if %iso%==1 call :ISO
echo.
echo ============================================================
echo    Finished
echo ============================================================
echo.

:E_Exit
if %_Debug% neq 0 goto :eof
echo.
echo Press 9 or q to exit.
choice /c 9Q /n
if errorlevel 1 (goto :eof) else (rem.)

$:DIR2ISO: #,# [PARAMS] directory file.iso
set ^ #=& set 1=%*& powershell -nop -c "$f0=[io.file]::ReadAllText('!_batp!');$0=($f0-split'\$%0:.*')[1];$1=$env:1-replace'([`@$])','`$1';iex(\"$0 `r`n %0 $1\")"& exit /b !errorlevel!
[Environment]::CurrentDirectory = (Get-Location -PSProvider FileSystem).ProviderPath
function :DIR2ISO ($dir, $iso, $efi=0, $vol='DVD_ROM') { if (!(test-path -Path $dir -pathtype Container)) {"[ERR] $dir\ :DIR2ISO";exit 1}; $dir2iso=@"
 using System; using System.IO; using System.Runtime.Interop`Services; using System.Runtime.Interop`Services.ComTypes;
 public class dir2iso {public int AveYo=2021; [Dll`Import("shlwapi",CharSet=CharSet.Unicode,PreserveSig=false)]
 internal static extern void SHCreateStreamOnFileEx(string f,uint m,uint d,bool b,IStream r,out IStream s);
 public static void Create(string file, ref object obj, int bs, int tb) { IStream dir=(IStream)obj, iso;
 try {SHCreateStreamOnFileEx(file,0x1001,0x80,true,null,out iso);} catch(Exception e) {Console.WriteLine(e.Message); return;}
 int d=tb>1024 ? 1024 : 1, pad=tb%d, block=bs*d, total=(tb-pad)/d, c=total>100 ? total/100 : total, i=1, MB=(bs/1024)*tb/1024;
 Console.Write("{0,3}%  {1}MB {2}",0,MB,file); if (pad > 0) dir.CopyTo(iso, pad * block, Int`Ptr.Zero, Int`Ptr.Zero);
 while (total-- > 0) {dir.CopyTo(iso, block, Int`Ptr.Zero, Int`Ptr.Zero); if (total % c == 0) {Console.Write("\r{0,3}%",i++);}}
 iso.Commit(0); Console.WriteLine("\r{0,3}%  {1}MB {2}", 100, MB, file); } }
"@; & { $cs=new-object CodeDom.Compiler.CompilerParameters; $cs.GenerateInMemory=1 #,# no`warnings
 $compile=(new-object Microsoft.CSharp.CSharpCodeProvider).CompileAssemblyFromSource($cs, $dir2iso)
 $BOOT=@(); $bootable=0; if ($efi) {$idx=0; $mbr_efi=@(0xEF); $images=@('efi\microsoft\boot\efisys.bin')} else {$idx=0,1; $mbr_efi=@(0,0xEF); $images=@('boot\etfsboot.com','efi\microsoft\boot\efisys.bin')}
 $idx|% { $bootimage=join-path $dir -child $images[$_]; if (test-path -Path $bootimage -pathtype Leaf) {
 $bin=new-object -ComObject ADODB.Stream; $bin.Open(); $bin.Type=1; $bin.LoadFromFile($bootimage)
 $opt=new-object -ComObject IMAPI2FS.BootOptions; $opt.AssignBootImage($bin.psobject.BaseObject); $opt.Manufacturer='Microsoft'
 $opt.PlatformId=$mbr_efi[$_]; $opt.Emulation=0; $bootable=1; $BOOT += $opt.psobject.BaseObject } }
 $fsi=new-object -ComObject IMAPI2FS.MsftFileSystemImage; $fsi.FileSystemsToCreate=4; $fsi.FreeMediaBlocks=0; $fsi.UDFRevision=0x102
 if ($bootable) {$fsi.BootImageOptionsArray=$BOOT}; $CONTENT=$fsi.Root; $CONTENT.AddTree($dir,$false); $fsi.VolumeName=$vol
 $obj=$fsi.CreateResultImage(); [dir2iso]::Create($iso,[ref]$obj.ImageStream,$obj.BlockSize,$obj.TotalBlocks) };[GC]::Collect()
} $:DIR2ISO: #,# export directory as (bootable) udf iso - lean and mean snippet by AveYo, 2021

:EndDebug
cmd /u /c type "!_log!_tmp.log">"!_log!_Debug.log"
(goto) &del "!_log!_tmp.log"
exit
