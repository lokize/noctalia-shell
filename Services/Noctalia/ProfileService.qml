pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

Singleton {
  id: root

  // Current active profile
  property string currentProfile: "default"
  property var profiles: [] // Array of profile names
  property bool isLoaded: false

  readonly property string profilesDir: Settings.configDir + "profiles/"
  readonly property string profilesFile: Settings.configDir + "profiles.json"

  signal profileChanged(string profileName)
  signal profileCreated(string profileName)
  signal profileDeleted(string profileName)
  signal profileRenamed(string oldName, string newName)
  signal profilesLoaded()

  Component.onCompleted: {
    ensureProfilesDirectory();
    loadProfiles();
  }

  // Ensure profiles directory exists
  function ensureProfilesDirectory() {
    Quickshell.execDetached(["mkdir", "-p", profilesDir]);
    Logger.i("ProfileService", "Profiles directory:", profilesDir);
  }

  // Load profiles metadata
  function loadProfiles() {
    profilesFileView.reload();
  }

  // FileView for profiles metadata
  FileView {
    id: profilesFileView
    path: root.profilesFile
    printErrors: false

    adapter: JsonAdapter {
      id: profilesAdapter
      property string activeProfile: "default"
      property list<var> profilesList: []
    }

    onLoaded: {
      root.currentProfile = profilesAdapter.activeProfile || "default";
      root.profiles = profilesAdapter.profilesList || ["default"];
      
      // Ensure default profile exists
      if (root.profiles.indexOf("default") === -1) {
        root.profiles.push("default");
      }

      // Ensure current profile exists
      if (root.profiles.indexOf(root.currentProfile) === -1) {
        root.currentProfile = "default";
      }

      Logger.i("ProfileService", "Loaded profiles:", root.profiles);
      Logger.i("ProfileService", "Active profile:", root.currentProfile);
      
      root.isLoaded = true;
      root.profilesLoaded();
    }

    onLoadFailed: function (error) {
      Logger.i("ProfileService", "No profiles file found, creating default");
      root.currentProfile = "default";
      root.profiles = ["default"];
      root.isLoaded = true;
      saveProfilesMetadata();
      root.profilesLoaded();
    }
  }

  // Save profiles metadata
  function saveProfilesMetadata() {
    profilesAdapter.activeProfile = root.currentProfile;
    profilesAdapter.profilesList = root.profiles;
    profilesFileView.writeAdapter();
    Logger.d("ProfileService", "Saved profiles metadata");
  }

  // Get settings file path for a profile
  function getProfileSettingsPath(profileName) {
    if (profileName === "default") {
      return Settings.configDir + "settings.json";
    }
    return profilesDir + profileName + "/settings.json";
  }

  // Get widgets settings file path for a profile
  function getProfileWidgetsSettingsPath(profileName) {
    if (profileName === "default") {
      return Settings.configDir + "settings-widgets.json";
    }
    return profilesDir + profileName + "/settings-widgets.json";
  }

  // Create a new profile
  function createProfile(profileName, copyFromCurrent) {
    if (!profileName || profileName.trim() === "") {
      Logger.e("ProfileService", "Invalid profile name");
      return false;
    }

    profileName = profileName.trim();

    // Check if profile already exists
    if (root.profiles.indexOf(profileName) !== -1) {
      Logger.e("ProfileService", "Profile already exists:", profileName);
      return false;
    }

    // Create profile directory
    var profileDir = profilesDir + profileName + "/";
    Quickshell.execDetached(["mkdir", "-p", profileDir]);

    if (copyFromCurrent) {
      // Copy current settings to new profile
      var currentSettingsPath = getProfileSettingsPath(root.currentProfile);
      var newSettingsPath = getProfileSettingsPath(profileName);
      
      var currentWidgetsPath = getProfileWidgetsSettingsPath(root.currentProfile);
      var newWidgetsPath = getProfileWidgetsSettingsPath(profileName);
      
      // Copy plugins.json for the profile
      var currentPluginsPath = root.currentProfile === "default" ? 
        Settings.configDir + "plugins.json" : 
        profilesDir + root.currentProfile + "/plugins.json";
      var newPluginsPath = profilesDir + profileName + "/plugins.json";

      Quickshell.execDetached(["cp", currentSettingsPath, newSettingsPath]);
      Quickshell.execDetached(["cp", currentWidgetsPath, newWidgetsPath]);
      Quickshell.execDetached(["cp", currentPluginsPath, newPluginsPath]);
      
      Logger.i("ProfileService", "Created profile with copy:", profileName);
    } else {
      // Copy default settings to new profile
      var defaultSettingsPath = Quickshell.shellDir + "/Assets/settings-default.json";
      var defaultWidgetsPath = Quickshell.shellDir + "/Assets/settings-widgets-default.json";
      
      var newSettingsPath = getProfileSettingsPath(profileName);
      var newWidgetsPath = getProfileWidgetsSettingsPath(profileName);
      
      // Create empty plugins.json for new profile
      var newPluginsPath = profilesDir + profileName + "/plugins.json";
      var emptyPlugins = '{"version":2,"states":{},"sources":[{"name":"Official Noctalia Plugins","url":"https://github.com/noctalia-dev/noctalia-plugins","enabled":true}]}';

      Quickshell.execDetached(["cp", defaultSettingsPath, newSettingsPath]);
      Quickshell.execDetached(["cp", defaultWidgetsPath, newWidgetsPath]);
      Quickshell.execDetached(["sh", "-c", "echo '" + emptyPlugins + "' > " + newPluginsPath]);
      
      Logger.i("ProfileService", "Created profile with defaults:", profileName);
    }

    // Add to profiles list
    var newProfiles = root.profiles.slice();
    newProfiles.push(profileName);
    root.profiles = newProfiles;

    saveProfilesMetadata();
    root.profileCreated(profileName);

    return true;
  }

  // Switch to a different profile
  function switchProfile(profileName) {
    if (!profileName || root.profiles.indexOf(profileName) === -1) {
      Logger.e("ProfileService", "Profile does not exist:", profileName);
      return false;
    }

    if (root.currentProfile === profileName) {
      Logger.i("ProfileService", "Already on profile:", profileName);
      return true;
    }

    Logger.i("ProfileService", "Switching profile from", root.currentProfile, "to", profileName);

    // Update current profile metadata only
    var oldProfile = root.currentProfile;
    root.currentProfile = profileName;

    saveProfilesMetadata();

    root.profileChanged(profileName);

    return true;
  }

  // Delete a profile
  function deleteProfile(profileName) {
    if (profileName === "default") {
      Logger.e("ProfileService", "Cannot delete default profile");
      return false;
    }

    if (root.profiles.indexOf(profileName) === -1) {
      Logger.e("ProfileService", "Profile does not exist:", profileName);
      return false;
    }

    if (root.currentProfile === profileName) {
      Logger.e("ProfileService", "Cannot delete active profile");
      return false;
    }

    // Delete profile directory
    var profileDir = profilesDir + profileName;
    Quickshell.execDetached(["rm", "-rf", profileDir]);

    // Remove from profiles list
    var newProfiles = [];
    for (var i = 0; i < root.profiles.length; i++) {
      if (root.profiles[i] !== profileName) {
        newProfiles.push(root.profiles[i]);
      }
    }
    root.profiles = newProfiles;

    saveProfilesMetadata();
    root.profileDeleted(profileName);

    Logger.i("ProfileService", "Deleted profile:", profileName);
    return true;
  }

  // Rename a profile
  function renameProfile(oldName, newName) {
    if (oldName === "default") {
      Logger.e("ProfileService", "Cannot rename default profile");
      return false;
    }

    if (!newName || newName.trim() === "") {
      Logger.e("ProfileService", "Invalid new profile name");
      return false;
    }

    newName = newName.trim();

    if (root.profiles.indexOf(oldName) === -1) {
      Logger.e("ProfileService", "Profile does not exist:", oldName);
      return false;
    }

    if (root.profiles.indexOf(newName) !== -1) {
      Logger.e("ProfileService", "Profile already exists:", newName);
      return false;
    }

    // Rename profile directory
    var oldDir = profilesDir + oldName;
    var newDir = profilesDir + newName;
    Quickshell.execDetached(["mv", oldDir, newDir]);

    // Update profiles list
    var newProfiles = [];
    for (var i = 0; i < root.profiles.length; i++) {
      if (root.profiles[i] === oldName) {
        newProfiles.push(newName);
      } else {
        newProfiles.push(root.profiles[i]);
      }
    }
    root.profiles = newProfiles;

    // Update current profile if needed
    if (root.currentProfile === oldName) {
      root.currentProfile = newName;
    }

    saveProfilesMetadata();
    root.profileRenamed(oldName, newName);

    Logger.i("ProfileService", "Renamed profile from", oldName, "to", newName);
    return true;
  }

  // Export profile to a file
  function exportProfile(profileName, destinationPath) {
    if (root.profiles.indexOf(profileName) === -1) {
      Logger.e("ProfileService", "Profile does not exist:", profileName);
      return false;
    }

    var profileDir = (profileName === "default") ? Settings.configDir : profilesDir + profileName + "/";
    
    // Create tar.gz of profile
    Quickshell.execDetached(["tar", "-czf", destinationPath, "-C", profileDir, "."]);

    Logger.i("ProfileService", "Exported profile:", profileName, "to", destinationPath);
    return true;
  }

  // Import profile from a file
  function importProfile(profileName, sourcePath) {
    if (!profileName || profileName.trim() === "") {
      Logger.e("ProfileService", "Invalid profile name");
      return false;
    }

    profileName = profileName.trim();

    if (root.profiles.indexOf(profileName) !== -1) {
      Logger.e("ProfileService", "Profile already exists:", profileName);
      return false;
    }

    // Create profile directory
    var profileDir = profilesDir + profileName + "/";
    Quickshell.execDetached(["mkdir", "-p", profileDir]);

    // Extract tar.gz to profile directory
    Quickshell.execDetached(["tar", "-xzf", sourcePath, "-C", profileDir]);

    // Add to profiles list
    var newProfiles = root.profiles.slice();
    newProfiles.push(profileName);
    root.profiles = newProfiles;

    saveProfilesMetadata();
    root.profileCreated(profileName);

    Logger.i("ProfileService", "Imported profile:", profileName, "from", sourcePath);
    return true;
  }

  // Get profile display info
  function getProfileInfo(profileName) {
    if (root.profiles.indexOf(profileName) === -1) {
      return null;
    }

    return {
      "name": profileName,
      "isActive": profileName === root.currentProfile,
      "isDefault": profileName === "default",
      "canDelete": profileName !== "default" && profileName !== root.currentProfile,
      "canRename": profileName !== "default",
      "settingsPath": getProfileSettingsPath(profileName),
      "pluginsCount": 0 // TODO: Count active plugins from settings
    };
  }

  // Get all profiles info
  function getAllProfilesInfo() {
    var infos = [];
    for (var i = 0; i < root.profiles.length; i++) {
      infos.push(getProfileInfo(root.profiles[i]));
    }
    return infos;
  }
}
