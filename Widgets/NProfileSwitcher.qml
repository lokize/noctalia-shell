import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Services.Noctalia
import qs.Widgets

NBox {
  id: root
  Layout.fillWidth: true
  color: Color.mSurfaceVariant
  radius: Style.radiusM
  implicitHeight: contentLayout.implicitHeight + Style.marginS * 2

  property string selectedProfile: ProfileService.currentProfile
  property string currentProfileIcon: ProfileService.profileIcons[selectedProfile] || "user"
  signal profileSwitched(string profileName)
  
  Connections {
    target: ProfileService
    function onProfileIconsChanged() {
      root.currentProfileIcon = ProfileService.profileIcons[root.selectedProfile] || "user";
    }
    function onProfileChanged(profileName) {
      root.selectedProfile = profileName;
      root.currentProfileIcon = ProfileService.profileIcons[profileName] || "user";
    }
  }
  
  Component.onCompleted: {
    Logger.i("NProfileSwitcher", "Current profile:", root.selectedProfile);
    Logger.i("NProfileSwitcher", "Profile icons:", JSON.stringify(ProfileService.profileIcons));
    Logger.i("NProfileSwitcher", "Icon for current:", root.currentProfileIcon);
    root.currentProfileIcon = ProfileService.profileIcons[root.selectedProfile] || "user";
  }

  RowLayout {
    id: contentLayout
    anchors.fill: parent
    anchors.margins: Style.marginS
    spacing: Style.marginS

    // Profile Avatar Circle
    Rectangle {
      width: 32
      height: 32
      radius: 16
      color: Color.mPrimary
      opacity: 0.2
      Layout.alignment: Qt.AlignVCenter

      NIcon {
        icon: root.currentProfileIcon
        color: Color.mPrimary
        pointSize: Style.fontSizeM
        anchors.centerIn: parent
      }
    }

    // Profile Info
    ColumnLayout {
      spacing: 2
      Layout.fillWidth: true
      Layout.alignment: Qt.AlignVCenter

      RowLayout {
        spacing: Style.marginXS
        Layout.fillWidth: true

        NText {
          text: I18n.tr("profiles.title").replace("s", "") 
          pointSize: Style.fontSizeS
          color: Color.mOnSurface
          font.weight: Font.Medium
        }

        // Active Badge
        Rectangle {
          width: 6
          height: 6
          radius: 3
          color: Color.mPrimary
          visible: true
          Layout.alignment: Qt.AlignVCenter
        }
      }

      NText {
        text: ProfileService.profiles.length + " " + (ProfileService.profiles.length === 1 ? I18n.tr("profiles.count-singular") : I18n.tr("profiles.count-plural"))
        pointSize: Style.fontSizeXS
        color: Color.mOnSurfaceVariant
        opacity: 0.7
      }
    }

    // Profile Selector
    NComboBox {
      id: profileCombo
      Layout.fillWidth: true
      Layout.preferredWidth: 140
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
        "profilesList": ProfileService.profiles,
        "profileIcons": ProfileService.profileIcons
      };
      
      var jsonString = JSON.stringify(metadata);
      var escapedJson = jsonString.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\$/g, "\\$");
      
      // Get the shell directory path for restart
      var shellPath = Quickshell.shellDir;
      var currentPid = Quickshell.processId;
      var lockFile = Settings.configDir + ".noctalia.lock";
      
      // STEP 3: Create a restart script that will be executed in background
      Qt.callLater(function() {
        // Restart script:
        // 1. Write metadata file
        // 2. Remove lock file to allow new instance
        // 3. Kill current process (giving it time to save)
        // 4. Wait for process to actually die
        // 5. Start new instance
        var restartScript = 
          "(" +
          "echo \"" + escapedJson + "\" > " + profilesFile + " && " +
          "rm -f " + lockFile + " && " +
          "sleep 0.3 && " +
          "kill -TERM " + currentPid + " && " +
          "sleep 0.5 && " +
          "while kill -0 " + currentPid + " 2>/dev/null; do sleep 0.1; done && " +
          "sleep 0.2 && " +
          "quickshell -p " + shellPath +
          ") &";
        
        Quickshell.execDetached(["sh", "-c", restartScript]);
      });
      
      root.profileSwitched(restartTimer.targetProfile);
    }
  }
}
