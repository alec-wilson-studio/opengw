// opengw setup helper (Windows Script Host, JScript): create or delete a Start menu shortcut.
// cscript shortcut.js create <lnk path> <target exe> <working dir>
// cscript shortcut.js delete <lnk path>
var a = WScript.Arguments;
var fs = new ActiveXObject("Scripting.FileSystemObject");
if (a.length >= 4 && a(0) == "create") {
	var dir = fs.GetParentFolderName(a(1));
	if (!fs.FolderExists(dir)) fs.CreateFolder(dir);
	var l = new ActiveXObject("WScript.Shell").CreateShortcut(a(1));
	l.TargetPath = a(2);
	l.WorkingDirectory = a(3);
	l.Description = "opengw";
	l.Save();
} else if (a.length >= 2 && a(0) == "delete") {
	if (fs.FileExists(a(1))) fs.DeleteFile(a(1));
} else {
	WScript.Echo("usage: shortcut.js create <lnk> <exe> <dir> | delete <lnk>");
	WScript.Quit(1);
}
