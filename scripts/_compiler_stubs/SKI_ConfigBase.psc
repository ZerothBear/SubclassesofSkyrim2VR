scriptname SKI_ConfigBase extends SKI_QuestBase hidden

string property ModName auto
string[] property Pages auto

string property CurrentPage
	string function get()
		return ""
	endFunction
endProperty

int property OPTION_FLAG_NONE = 0 autoReadOnly
int property OPTION_FLAG_DISABLED = 1 autoReadOnly

int property LEFT_TO_RIGHT = 1 autoReadOnly
int property TOP_TO_BOTTOM = 2 autoReadOnly

event OnConfigInit()
endEvent

event OnConfigOpen()
endEvent

event OnConfigClose()
endEvent

event OnVersionUpdate(int aVersion)
endEvent

event OnPageReset(string a_page)
endEvent

event OnOptionHighlight(int a_option)
endEvent

event OnOptionSelect(int a_option)
endEvent

int function GetVersion()
	return 1
endFunction

function ForcePageReset()
endFunction

function SetTitleText(string a_text)
endFunction

function SetInfoText(string a_text)
endFunction

function SetCursorPosition(int a_position)
endFunction

function SetCursorFillMode(int a_fillMode)
endFunction

int function AddEmptyOption()
	return 0
endFunction

int function AddHeaderOption(string a_text, int a_flags = 0)
	return 0
endFunction

int function AddTextOption(string a_text, string a_value, int a_flags = 0)
	return 0
endFunction

function SetTextOptionValue(int a_option, string a_value, bool a_noUpdate = false)
endFunction

bool function ShowMessage(string a_message, bool a_withCancel = true, string a_acceptLabel = "$Accept", string a_cancelLabel = "$Cancel")
	return true
endFunction
