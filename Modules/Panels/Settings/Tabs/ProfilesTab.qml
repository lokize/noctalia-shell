import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Services.Noctalia
import qs.Services.UI
import qs.Widgets

ColumnLayout {
  id: root

  spacing: Style.marginL

  // Force model refresh when profiles change
  Connections {
    target: ProfileService
    function onProfileCreated() {
      profileRepeater.model = ProfileService.profiles.filter(function(profile) {
        return profile !== ProfileService.currentProfile;
      });
    }
    function onProfileDeleted() {
      profileRepeater.model = ProfileService.profiles.filter(function(profile) {
        return profile !== ProfileService.currentProfile;
      });
    }
    function onProfileRenamed() {
      profileRepeater.model = ProfileService.profiles.filter(function(profile) {
        return profile !== ProfileService.currentProfile;
      });
    }
    function onProfileChanged() {
      profileRepeater.model = ProfileService.profiles.filter(function(profile) {
        return profile !== ProfileService.currentProfile;
      });
    }
  }

  // Description only (without repeated title)
  NText {
    text: I18n.tr("profiles.description")
    color: Color.mOnSurfaceVariant
    pointSize: Style.fontSizeS
    wrapMode: Text.Wrap
    Layout.fillWidth: true
  }

  // Current profile indicator
  NBox {
    id: currentProfileBox
    Layout.fillWidth: true
    Layout.minimumHeight: 60
    Layout.topMargin: Style.marginL
    
    property string currentProfileIcon: ProfileService.profileIcons[ProfileService.currentProfile] || "user"
    
    Connections {
      target: ProfileService
      function onProfileIconsChanged() {
        currentProfileBox.currentProfileIcon = ProfileService.profileIcons[ProfileService.currentProfile] || "user";
      }
      function onProfileChanged(profileName) {
        currentProfileBox.currentProfileIcon = ProfileService.profileIcons[profileName] || "user";
      }
    }

    RowLayout {
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginM

      Rectangle {
        width: 36
        height: 36
        radius: 18
        color: Color.mPrimary
        opacity: 0.2
        Layout.alignment: Qt.AlignVCenter
        
        NIcon {
          icon: currentProfileBox.currentProfileIcon
          color: Color.mPrimary
          pointSize: Style.fontSizeL
          anchors.centerIn: parent
        }
      }

      NText {
        text: I18n.tr("profiles.current-profile", {
          "profile": ProfileService.currentProfile
        })
        font.weight: Font.Medium
        color: Color.mOnSurface
        pointSize: Style.fontSizeM
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
      }
    }
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginL
    Layout.bottomMargin: Style.marginM
  }

  // Profile list (excluding active profile)
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Style.marginS

    Repeater {
      id: profileRepeater
      model: ProfileService.profiles.filter(function(profile) {
        return profile !== ProfileService.currentProfile;
      })

      delegate: Item {
        required property string modelData
        required property int index
        
        Layout.fillWidth: true
        Layout.preferredHeight: 60

        property var profileInfo: ProfileService.getProfileInfo(modelData)
        property bool isActive: profileInfo.isActive
        property bool isDefault: profileInfo.isDefault
        property string profileIcon: ProfileService.profileIcons[modelData] || "user"
        
        Connections {
          target: ProfileService
          function onProfileIconsChanged() {
            profileIcon = ProfileService.profileIcons[modelData] || "user";
          }
        }

        NBox {
          anchors.fill: parent

          RowLayout {
            anchors.fill: parent
            anchors.margins: Style.marginM
            spacing: Style.marginM

            // Profile icon
            Rectangle {
              width: 36
              height: 36
              radius: 18
              color: Color.mPrimary
              opacity: 0.15
              Layout.alignment: Qt.AlignVCenter
              
              NIcon {
                icon: profileIcon
                color: isActive ? Color.mPrimary : Color.mOnSurfaceVariant
                pointSize: Style.fontSizeL
                anchors.centerIn: parent
              }
            }

            // Profile info
            ColumnLayout {
              Layout.fillWidth: true
              spacing: 4
              Layout.alignment: Qt.AlignVCenter

              NText {
                text: modelData
                font.weight: isActive ? Font.Bold : Font.Medium
                color: isActive ? Color.mPrimary : Color.mOnSurface
                pointSize: Style.fontSizeM
              }

              NText {
                text: isActive ? I18n.tr("profiles.active") : 
                      (isDefault ? I18n.tr("profiles.default") : I18n.tr("profiles.custom"))
                pointSize: Style.fontSizeXS
                color: Color.mOnSurfaceVariant
                visible: text !== ""
              }
            }

            // Actions
            RowLayout {
              spacing: Style.marginXS
              Layout.alignment: Qt.AlignVCenter
              Layout.minimumWidth: 120 // Fixed width to ensure alignment

              // Switch button - icon only for consistency
              NIconButton {
                icon: "arrow-right"
                tooltipText: I18n.tr("profiles.switch")
                visible: !isActive
                opacity: !isActive ? 1 : 0
                Layout.preferredWidth: visible ? implicitWidth : 0
                onClicked: {
                  // STEP 1: Save current profile settings immediately
                  Settings.saveImmediate();
                  
                  // STEP 2: Update profiles metadata
                  var profilesFile = Settings.configDir + "profiles.json";
                  var metadata = {
                    "activeProfile": modelData,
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
                }
              }

              // Rename button
              NIconButton {
                icon: "edit"
                tooltipText: I18n.tr("common.rename")
                visible: profileInfo.canRename
                onClicked: renameDialog.open(modelData)
              }

              // Delete button
              NIconButton {
                icon: "trash"
                tooltipText: I18n.tr("common.delete")
                visible: profileInfo.canDelete
                onClicked: deleteDialog.open(modelData)
              }
            }
          }
        }
      }
    }
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
  }

  // Action buttons - same width for all
  RowLayout {
    Layout.fillWidth: true
    spacing: Style.marginS

    NButton {
      text: I18n.tr("profiles.create-new")
      icon: "plus"
      Layout.fillWidth: true
      Layout.preferredWidth: 0
      onClicked: createDialog.open()
    }

    NButton {
      text: I18n.tr("profiles.import")
      icon: "download"
      Layout.fillWidth: true
      Layout.preferredWidth: 0
      onClicked: importDialog.open()
    }

    NButton {
      text: I18n.tr("profiles.export")
      icon: "upload"
      Layout.fillWidth: true
      Layout.preferredWidth: 0
      onClicked: exportDialog.open()
    }
  }

  // Create profile dialog
  Popup {
    id: createDialog
    anchors.centerIn: parent
    width: Math.min(500, parent.width - Style.marginXL * 2)
    modal: true
    padding: Style.marginL

    property string profileName: ""
    property bool copyFromCurrent: true
    property string selectedIcon: "user"
    property bool profileExists: ProfileService.profiles.indexOf(profileName.trim()) !== -1

    function open() {
      profileName = "";
      copyFromCurrent = true;
      selectedIcon = "user";
      createDialog.visible = true;
      nameInput.forceActiveFocus();
    }

    background: Rectangle {
      color: Color.mSurface
      radius: Style.radiusL
      border.width: Style.borderS
      border.color: Color.mOutline
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: Style.marginM

      NText {
        text: I18n.tr("profiles.create-dialog.title")
        pointSize: Style.fontSizeL
        font.weight: Font.Bold
        color: Color.mOnSurface
      }

      NText {
        text: I18n.tr("profiles.create-dialog.description")
        color: Color.mOnSurfaceVariant
        wrapMode: Text.Wrap
        Layout.fillWidth: true
      }

      NTextInput {
        id: nameInput
        Layout.fillWidth: true
        placeholderText: I18n.tr("profiles.create-dialog.name-placeholder")
        text: createDialog.profileName
        onTextChanged: createDialog.profileName = text
        onEditingFinished: {
          if (createDialog.profileName.trim() !== "" && !createDialog.profileExists) {
            createButton.clicked();
          }
        }
      }

      NText {
        visible: createDialog.profileExists && createDialog.profileName.trim() !== ""
        text: I18n.tr("profiles.error-exists")
        color: Color.mError
        pointSize: Style.fontSizeS
        Layout.fillWidth: true
      }

      NCheckbox {
        Layout.fillWidth: true
        label: I18n.tr("profiles.create-dialog.copy-current")
        checked: createDialog.copyFromCurrent
        onToggled: createDialog.copyFromCurrent = checked
      }
      
      // Icon Selector
      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.marginS
        
        NText {
          text: "Profile Icon"
          color: Color.mOnSurface
          font.weight: Font.Medium
        }
        
        // Icon Grid
        GridLayout {
          Layout.fillWidth: true
          columns: 10
          rowSpacing: Style.marginXS
          columnSpacing: Style.marginXS
          
          Repeater {
            model: ProfileService.availableIcons
            
            Rectangle {
              Layout.preferredWidth: 40
              Layout.preferredHeight: 40
              Layout.fillWidth: true
              radius: Style.radiusS
              color: createDialog.selectedIcon === modelData ? Color.mPrimary : Color.mSurfaceVariant
              border.width: Style.borderS
              border.color: createDialog.selectedIcon === modelData ? Color.mPrimary : Color.mOutline
              
              NIcon {
                icon: modelData
                color: createDialog.selectedIcon === modelData ? Color.mOnPrimary : Color.mOnSurfaceVariant
                pointSize: Style.fontSizeM
                anchors.centerIn: parent
              }
              
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onEntered: parent.scale = 1.1
                onExited: parent.scale = 1.0
                onClicked: createDialog.selectedIcon = modelData
              }
              
              Behavior on scale {
                NumberAnimation { duration: 100 }
              }
            }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        Item { Layout.fillWidth: true }

        NButton {
          text: I18n.tr("common.cancel")
          onClicked: createDialog.close()
        }

        NButton {
          id: createButton
          text: I18n.tr("common.create")
          enabled: createDialog.profileName.trim() !== "" && !createDialog.profileExists
          onClicked: {
            Logger.i("ProfilesTab", "Creating profile with icon:", createDialog.selectedIcon);
            if (ProfileService.createProfile(createDialog.profileName, createDialog.copyFromCurrent, createDialog.selectedIcon)) {
              ToastService.showNotice(
                I18n.tr("profiles.created-title"),
                I18n.tr("profiles.created-description", {
                  "profile": createDialog.profileName
                })
              );
              createDialog.close();
            } else {
              ToastService.showError(
                I18n.tr("profiles.error-title"),
                I18n.tr("profiles.error-create")
              );
            }
          }
        }
      }
    }
  }

  // Rename profile dialog
  Popup {
    id: renameDialog
    anchors.centerIn: parent
    width: Math.min(500, parent.width - Style.marginXL * 2)
    modal: true
    padding: Style.marginL

    property string oldName: ""
    property string newName: ""
    property string selectedIcon: "user"

    function open(profileName) {
      oldName = profileName;
      newName = profileName;
      selectedIcon = ProfileService.getProfileIcon(profileName);
      renameDialog.visible = true;
      renameInput.forceActiveFocus();
      renameInput.selectAll();
    }

    background: Rectangle {
      color: Color.mSurface
      radius: Style.radiusL
      border.width: Style.borderS
      border.color: Color.mOutline
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: Style.marginM

      NText {
        text: I18n.tr("profiles.rename-dialog.title")
        pointSize: Style.fontSizeL
        font.weight: Font.Bold
        color: Color.mOnSurface
      }

      NTextInput {
        id: renameInput
        Layout.fillWidth: true
        text: renameDialog.newName
        onTextChanged: renameDialog.newName = text
        onEditingFinished: {
          if (renameDialog.newName.trim() !== "" && renameDialog.newName !== renameDialog.oldName) {
            renameButton.clicked();
          }
        }
      }
      
      // Icon Selector
      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.marginS
        
        NText {
          text: "Profile Icon"
          color: Color.mOnSurface
          font.weight: Font.Medium
        }
        
        // Icon Grid
        GridLayout {
          Layout.fillWidth: true
          columns: 10
          rowSpacing: Style.marginXS
          columnSpacing: Style.marginXS
          
          Repeater {
            model: ProfileService.availableIcons
            
            Rectangle {
              Layout.preferredWidth: 40
              Layout.preferredHeight: 40
              Layout.fillWidth: true
              radius: Style.radiusS
              color: renameDialog.selectedIcon === modelData ? Color.mPrimary : Color.mSurfaceVariant
              border.width: Style.borderS
              border.color: renameDialog.selectedIcon === modelData ? Color.mPrimary : Color.mOutline
              
              NIcon {
                icon: modelData
                color: renameDialog.selectedIcon === modelData ? Color.mOnPrimary : Color.mOnSurfaceVariant
                pointSize: Style.fontSizeM
                anchors.centerIn: parent
              }
              
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onEntered: parent.scale = 1.1
                onExited: parent.scale = 1.0
                onClicked: renameDialog.selectedIcon = modelData
              }
              
              Behavior on scale {
                NumberAnimation { duration: 100 }
              }
            }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        Item { Layout.fillWidth: true }

        NButton {
          text: I18n.tr("common.cancel")
          onClicked: renameDialog.close()
        }

        NButton {
          id: renameButton
          text: I18n.tr("common.save")
          enabled: renameDialog.newName.trim() !== ""
          onClicked: {
            var needsRename = renameDialog.newName !== renameDialog.oldName;
            var needsIconUpdate = renameDialog.selectedIcon !== ProfileService.getProfileIcon(renameDialog.oldName);
            
            if (needsRename) {
              if (!ProfileService.renameProfile(renameDialog.oldName, renameDialog.newName)) {
                ToastService.showError(
                  I18n.tr("profiles.error-title"),
                  I18n.tr("profiles.error-rename")
                );
                return;
              }
            }
            
            if (needsIconUpdate) {
              var targetName = needsRename ? renameDialog.newName : renameDialog.oldName;
              ProfileService.setProfileIcon(targetName, renameDialog.selectedIcon);
            }
            
            ToastService.showNotice(
              I18n.tr("profiles.renamed-title"),
              I18n.tr("profiles.renamed-description", {
                "old": renameDialog.oldName,
                "new": renameDialog.newName
              })
            );
            renameDialog.close();
          }
        }
      }
    }
  }

  // Delete profile dialog
  Popup {
    id: deleteDialog
    anchors.centerIn: parent
    width: Math.min(400, parent.width - Style.marginXL * 2)
    modal: true
    padding: Style.marginL

    property string profileName: ""

    function open(name) {
      profileName = name;
      deleteDialog.visible = true;
    }

    background: Rectangle {
      color: Color.mSurface
      radius: Style.radiusL
      border.width: Style.borderS
      border.color: Color.mError
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: Style.marginM

      NText {
        text: I18n.tr("profiles.delete-dialog.title")
        pointSize: Style.fontSizeL
        font.weight: Font.Bold
        color: Color.mError
      }

      NText {
        text: I18n.tr("profiles.delete-dialog.description", {
          "profile": deleteDialog.profileName
        })
        color: Color.mOnSurfaceVariant
        wrapMode: Text.Wrap
        Layout.fillWidth: true
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        Item { Layout.fillWidth: true }

        NButton {
          text: I18n.tr("common.cancel")
          onClicked: deleteDialog.close()
        }

        NButton {
          text: I18n.tr("common.delete")
          backgroundColor: Color.mError
          onClicked: {
            if (ProfileService.deleteProfile(deleteDialog.profileName)) {
              ToastService.showNotice(
                I18n.tr("profiles.deleted-title"),
                I18n.tr("profiles.deleted-description", {
                  "profile": deleteDialog.profileName
                })
              );
              deleteDialog.close();
            } else {
              ToastService.showError(
                I18n.tr("profiles.error-title"),
                I18n.tr("profiles.error-delete")
              );
            }
          }
        }
      }
    }
  }

  // Export dialog
  Popup {
    id: exportDialog
    anchors.centerIn: parent
    width: Math.min(400, parent.width - Style.marginXL * 2)
    modal: true
    padding: Style.marginL

    function open() {
      exportDialog.visible = true;
    }

    background: Rectangle {
      color: Color.mSurface
      radius: Style.radiusL
      border.width: Style.borderS
      border.color: Color.mOutline
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: Style.marginM

      NText {
        text: I18n.tr("profiles.export-dialog.title")
        pointSize: Style.fontSizeL
        font.weight: Font.Bold
        color: Color.mOnSurface
      }

      NText {
        text: I18n.tr("profiles.export-dialog.description")
        color: Color.mOnSurfaceVariant
        wrapMode: Text.Wrap
        Layout.fillWidth: true
      }

      NButton {
        Layout.fillWidth: true
        text: I18n.tr("profiles.export-current")
        icon: "upload"
        onClicked: {
          var timestamp = new Date().toISOString().replace(/[:.]/g, "-").substring(0, 19);
          var filename = "noctalia-profile-" + ProfileService.currentProfile + "-" + timestamp + ".tar.gz";
          var destination = Settings.data.general.avatarImage.replace("/.face", "") + "/" + filename;
          
          if (ProfileService.exportProfile(ProfileService.currentProfile, destination)) {
            ToastService.showNotice(
              I18n.tr("profiles.exported-title"),
              I18n.tr("profiles.exported-description", {
                "file": filename
              })
            );
            exportDialog.close();
          } else {
            ToastService.showError(
              I18n.tr("profiles.error-title"),
              I18n.tr("profiles.error-export")
            );
          }
        }
      }

      NButton {
        Layout.fillWidth: true
        text: I18n.tr("common.cancel")
        onClicked: exportDialog.close()
      }
    }
  }

  // Import dialog
  Popup {
    id: importDialog
    anchors.centerIn: parent
    width: Math.min(500, parent.width - Style.marginXL * 2)
    modal: true
    padding: Style.marginL

    property string profileName: ""
    property string filePath: ""

    function open() {
      profileName = "";
      filePath = "";
      importDialog.visible = true;
    }

    background: Rectangle {
      color: Color.mSurface
      radius: Style.radiusL
      border.width: Style.borderS
      border.color: Color.mOutline
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: Style.marginM

      NText {
        text: I18n.tr("profiles.import-dialog.title")
        pointSize: Style.fontSizeL
        font.weight: Font.Bold
        color: Color.mOnSurface
      }

      NText {
        text: I18n.tr("profiles.import-dialog.description")
        color: Color.mOnSurfaceVariant
        wrapMode: Text.Wrap
        Layout.fillWidth: true
      }

      NTextInput {
        Layout.fillWidth: true
        placeholderText: I18n.tr("profiles.import-dialog.name-placeholder")
        text: importDialog.profileName
        onTextChanged: importDialog.profileName = text
      }

      NTextInputButton {
        Layout.fillWidth: true
        placeholderText: I18n.tr("profiles.import-dialog.file-placeholder")
        text: importDialog.filePath
        buttonIcon: "folder-open"
        buttonTooltip: I18n.tr("common.browse")
        onButtonClicked: importFilePicker.openFilePicker()
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.marginM

        Item { Layout.fillWidth: true }

        NButton {
          text: I18n.tr("common.cancel")
          onClicked: importDialog.close()
        }

        NButton {
          text: I18n.tr("common.import")
          enabled: importDialog.profileName.trim() !== "" && importDialog.filePath.trim() !== ""
          onClicked: {
            if (ProfileService.importProfile(importDialog.profileName, importDialog.filePath)) {
              ToastService.showNotice(
                I18n.tr("profiles.imported-title"),
                I18n.tr("profiles.imported-description", {
                  "profile": importDialog.profileName
                })
              );
              importDialog.close();
            } else {
              ToastService.showError(
                I18n.tr("profiles.error-title"),
                I18n.tr("profiles.error-import")
              );
            }
          }
        }
      }
    }
  }

  // File picker for import
  NFilePicker {
    id: importFilePicker
    title: I18n.tr("profiles.import-dialog.file-placeholder")
    selectionMode: "files"
    nameFilters: ["*.tar.gz"]
    initialPath: Settings.data.general.avatarImage.replace("/.face", "") || Quickshell.env("HOME")
    onAccepted: paths => {
      if (paths.length > 0) {
        importDialog.filePath = paths[0];
      }
    }
  }
}
