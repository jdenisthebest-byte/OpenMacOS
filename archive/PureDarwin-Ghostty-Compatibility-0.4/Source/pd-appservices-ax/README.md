# PureDarwin accessibility trust compatibility

This guest does not have an authorization service for granting
cross-application accessibility privileges. The standard trust queries
return false, including when the caller requests a prompt; they grant
nothing and do not alter permissions. Ghostty's global shortcuts still
cannot use the macOS accessibility route. The add-on is not an
accessibility service.

The patcher checks the exact stock unsigned PureDarwin ApplicationServices
file. Put a copy extracted from your disposable VM in
`upstream/GuestApplicationServices`. It is not redistributed here.

If built with `PD_DOCK_PREFS=1`, the CoreDock additions read and persist
the active user's InstaDock AutoHide preference, leave managed values
alone, and report the integrated InstaDock variant's bottom-center layout.
The test restores the previous setting. The change does not notify or
restart a running Dock; live auto-hide and layout switching are untested.
