import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Services.Noctalia
import qs.Widgets

RowLayout {
  id: root
  spacing: Style.marginS
  Layout.fillWidth: true

  property string selectedProfile: ProfileService.currentProfile
  signal profileSwitched(string profileName)

  NIcon {
    icon: "user"
    color: Color.mPrimary
    pointSize: Style.fontSizeM
    Layout.alignment: Qt.AlignVCenter
  }

  NText {
    text: I18n.tr("profiles.title").replace("s", "") 
    pointSize: Style.fontSizeS
    color: Color.mOnSurfaceVariant
    font.weight: Font.Medium
    Layout.alignment: Qt.AlignVCenter
  }

  NComboBox {
    id: profileCombo
    Layout.fillWidth: true
    minimumWidth: 120
    model: ProfileService.profiles.map(function(profile) {
      return { key: profile, name: profile };
    })
    currentKey: root.selectedProfile
    onSelected: function(key) {
      if (key !== root.selectedProfile) {
        root.selectedProfile = key;
        
        // Use a timer to ensure all UI operations complete before restart
        restartTimer.targetProfile = key;
        restartTimer.start();
      }
    }
  }
  
  Timer {
    id: restartTimer
    interval: 100
    property string targetProfile: ""
    
    onTriggered: {
      // STEP 1: Save current profile settings immediately
      Settings.saveImmediate();
      
      // STEP 2: Update profiles metadata
      var profilesFile = Settings.configDir + "profiles.json";
      var metadata = {
        "activeProfile": restartTimer.targetProfile,
        "profilesList": ProfileService.profiles
      };
      
      var jsonString = JSON.stringify(metadata);
      var escapedJson = jsonString.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\$/g, "\\$");
      
      // Get the shell directory path for restart
      var shellPath = Quickshell.shellDir;
      
      // STEP 3: Schedule restart after a delay to ensure settings are saved
      Qt.callLater(function() {
        // Restart command: write metadata, wait for file write, kill and restart
        Quickshell.execDetached([
          "sh", "-c",
          "echo \"" + escapedJson + "\" > " + profilesFile + 
          " && sleep 1 && kill " + Quickshell.processId + 
          " && quickshell -p " + shellPath
        ]);
      });
      
      root.profileSwitched(restartTimer.targetProfile);
    }
  }
}
