# Sourced by the simulator scripts. Finds the Windows Connect IQ folders from WSL.
# ~/.Garmin/ConnectIQ must point to %APPDATA%\Garmin\ConnectIQ (see README), or set CIQ_HOME.
CIQ_HOME="${CIQ_HOME:-$(realpath "$HOME/.Garmin/ConnectIQ")}"
# newest installed SDK, unless CIQ_SDK is set
CIQ_SDK="${CIQ_SDK:-$(ls -d "$CIQ_HOME"/Sdks/connectiq-sdk-win-* 2>/dev/null | sort | tail -1)}"
SDK_BIN="$CIQ_SDK/bin"
WIN_HOME="${CIQ_HOME%/AppData/Roaming/Garmin/ConnectIQ}"
if [[ ! -x "$SDK_BIN/shell.exe" || "$WIN_HOME" == "$CIQ_HOME" ]]; then
  echo "Connect IQ SDK non trovato: controlla ~/.Garmin/ConnectIQ o imposta CIQ_HOME e CIQ_SDK" >&2
  exit 1
fi
