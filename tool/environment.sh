# Optional for the original development Mac. Source this file from a POSIX shell.
geo_tools="$HOME/.local/share/geostamp-tools"
if [ -x "$geo_tools/stable/flutter/bin/flutter" ]; then
  export ANDROID_HOME="$geo_tools/android-sdk"
  export JAVA_HOME="$geo_tools/jdk21/Contents/Home"
  export PATH="$geo_tools/stable/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
fi
unset geo_tools
