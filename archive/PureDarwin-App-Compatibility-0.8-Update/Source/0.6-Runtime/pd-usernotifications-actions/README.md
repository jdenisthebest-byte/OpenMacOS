# UserNotifications action and category values

Local immutable notification action/category objects and registration
for the current process. Invalid or duplicate identifiers do not replace
the previous valid snapshot. This does not change the installed
notification service's behavior: there is no notification authorization
and no action is sent or executed. The VM fixtures exercised immutable
metadata, asynchronous readback, and the stock authorization denial.
