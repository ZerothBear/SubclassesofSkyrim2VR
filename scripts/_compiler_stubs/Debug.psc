Scriptname Debug Hidden

; Compile-time stub for Debug native functions.

; Outputs a string to the Papyrus log
Function Trace(string asTextToPrint, int aiSeverity = 0) native global

; Sends a notification message to the HUD
Function Notification(string asNotificationText) native global

; Opens the specified console command and runs a command on it
Function SendAnimationEvent(ObjectReference arRef, string asEventName) native global

; Displays a message box with the given text
Function MessageBox(string asMessageBoxText) native global

; Toggles AI processing
Function ToggleAI() native global

; Toggles collision
Function ToggleCollisions() native global

; Toggles menus
Function ToggleMenus() native global

; Set a quest's stage
Function SetGodMode(bool abGodMode) native global

; Open the user log
bool Function OpenUserLog(string asLogName) native global

; Trace to a user log
bool Function TraceUser(string asLogName, string asTextToPrint, int aiSeverity = 0) native global

; Close the user log
Function CloseUserLog(string asLogName) native global

; Start a script profiler
Function StartScriptProfiling(string asScriptName) native global

; Stop a script profiler
Function StopScriptProfiling(string asScriptName) native global

; Start a stack profiler
Function StartStackProfiling() native global

; Stop a stack profiler
Function StopStackProfiling() native global
