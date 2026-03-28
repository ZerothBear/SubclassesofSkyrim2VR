Scriptname Input Hidden

; Subset of SKSE Input functions needed for CSF controller navigation

; Returns keycode bound to a control for given device
; deviceType: 0=keyboard, 1=mouse, 2=gamepad, 0xFF=auto detect
int Function GetMappedKey(string control, int deviceType = 0xFF) global native

; Returns whether a key is pressed
bool Function IsKeyPressed(Int dxKeycode) global native

; How many keys are currently pressed
int Function GetNumKeysPressed() global native

; Get the Nth currently pressed key (0-indexed)
int Function GetNthKeyPressed(int n) global native
