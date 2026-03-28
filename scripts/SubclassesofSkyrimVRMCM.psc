Scriptname SubclassesofSkyrimVRMCM extends SKI_ConfigBase

String _pageStatus = "Perk Build"
String _modTitle = "Subclasses of Skyrim 2 VR"

Bool _topologyLoaded = False
Bool _hasSnapshot = False
Int _tierCount = 0
String[] _tierDisplayNames
String[] _tierSelectedNames
String[] _tierDescriptions
Bool[] _tierSelectedEarned
Int[] _tierOptionIds

Int _pointsRemaining = 0
Int _pointsSpent = 0
Int _pointsReceived = 0
Int _baselineRemaining = 0
Int _activeNodeCount = 0
Int _earnedNodeCount = 0
String _updatedAtUTC = ""

Int _pointsRemainingOption = -1
Int _pointsSpentOption = -1
Int _pointsReceivedOption = -1
Int _baselineRemainingOption = -1
Int _activeNodesOption = -1
Int _earnedNodesOption = -1
Int _updatedAtOption = -1

Int _detailTierOption = -1
Int _detailPerkOption = -1
Int _detailStatusOption = -1
Int _detailLine1Option = -1
Int _detailLine2Option = -1
Int _detailLine3Option = -1
Int _detailLine4Option = -1
Int _selectedTierIndex = -1

Event OnConfigInit()
	ModName = _modTitle
	Pages = new String[1]
	Pages[0] = _pageStatus
EndEvent

Int Function GetVersion()
	return 2
EndFunction

Event OnConfigOpen()
	_selectedTierIndex = -1
	SendModEvent("CSFVR_RequestStatusRefresh")
	Utility.WaitMenuMode(0.1)
	ForcePageReset()
EndEvent

Event OnPageReset(String a_page)
	If a_page != "" && a_page != _pageStatus
		return
	EndIf

	CacheRuntimeState()
	SetTitleText(_pageStatus)
	BuildStatusPage()
EndEvent

Event OnOptionHighlight(Int a_option)
	Int tierIndex = FindTierIndexByOption(a_option)
	If tierIndex >= 0
		SetInfoText(_tierDescriptions[tierIndex])
		return
	EndIf

	If a_option == _pointsRemainingOption
		SetInfoText("Perk points currently available to spend.")
		return
	EndIf

	If a_option == _pointsSpentOption
		SetInfoText("Points spent beyond the baseline nodes.")
		return
	EndIf

	If a_option == _pointsReceivedOption
		SetInfoText("Total points received in the current snapshot.")
		return
	EndIf

	If a_option == _baselineRemainingOption
		SetInfoText("Remaining points captured in the baseline snapshot.")
		return
	EndIf

	If a_option == _activeNodesOption
		SetInfoText("Total nodes currently active, including baseline nodes.")
		return
	EndIf

	If a_option == _earnedNodesOption
		SetInfoText("Nodes purchased beyond the baseline snapshot.")
		return
	EndIf

	If a_option == _updatedAtOption
		SetInfoText("UTC timestamp of the latest mirrored runtime snapshot.")
		return
	EndIf

	SetInfoText("")
EndEvent

Event OnOptionSelect(Int a_option)
	Int tierIndex = FindTierIndexByOption(a_option)
	If tierIndex >= 0
		_selectedTierIndex = tierIndex
		ForcePageReset()
		return
	EndIf

	OnOptionHighlight(a_option)
EndEvent

Function CacheRuntimeState()
	_topologyLoaded = SOS2VR_CustomSkills.IsTopologyLoaded()
	_hasSnapshot = SOS2VR_CustomSkills.HasCurrentProgressSnapshot()
	_tierCount = SOS2VR_CustomSkills.GetSelectionTierCount()
	If _tierCount < 0
		_tierCount = 0
	ElseIf _tierCount > 7
		_tierCount = 7
	EndIf

	_tierDisplayNames = new String[7]
	_tierSelectedNames = new String[7]
	_tierDescriptions = new String[7]
	_tierSelectedEarned = new Bool[7]
	_tierOptionIds = new Int[7]

	Int i = 0
	While i < _tierCount
		Int tierOrdinal = i + 1
		_tierDisplayNames[i] = SOS2VR_CustomSkills.GetSelectionTierDisplayName(tierOrdinal)
		If _tierDisplayNames[i] == ""
			_tierDisplayNames[i] = "Tier " + tierOrdinal
		EndIf

		_tierSelectedNames[i] = SOS2VR_CustomSkills.GetSelectionTierSelectedNodeName(tierOrdinal)
		If _tierSelectedNames[i] == ""
			_tierSelectedNames[i] = "None"
		EndIf

		_tierDescriptions[i] = SOS2VR_CustomSkills.GetSelectionTierSelectedNodeDescription(tierOrdinal)
		If _tierDescriptions[i] == ""
			_tierDescriptions[i] = "No perk in this tier has been selected yet."
		EndIf

		_tierSelectedEarned[i] = SOS2VR_CustomSkills.IsSelectionTierSelectedNodeEarned(tierOrdinal)
		_tierOptionIds[i] = -1
		i += 1
	EndWhile

	_pointsRemaining = SOS2VR_CustomSkills.GetCurrentPointsRemaining()
	_pointsSpent = SOS2VR_CustomSkills.GetCurrentPointsSpent()
	_pointsReceived = SOS2VR_CustomSkills.GetCurrentPointsReceived()
	_baselineRemaining = SOS2VR_CustomSkills.GetCurrentBaselineRemainingPoints()
	_activeNodeCount = SOS2VR_CustomSkills.GetCurrentActiveNodeCount()
	_earnedNodeCount = SOS2VR_CustomSkills.GetCurrentEarnedNodeCount()
	_updatedAtUTC = SOS2VR_CustomSkills.GetCurrentSnapshotUpdatedAtUTC()
EndFunction

Function BuildStatusPage()
	String detailTierLabel = "Tier"
	String detailPerk = "Unavailable"
	String detailStatusLabel = "Status"
	String detailLine1Label = "Description"
	String detailLine2Label = ""
	String detailLine3Label = ""
	String detailLine4Label = ""
	String[] detailLines = new String[4]
	String infoText = "Loading current topology status."

	If !_topologyLoaded
		detailTierLabel = "Tier: Topology"
		detailPerk = "Missing"
		detailStatusLabel = "Status: Unavailable"
		detailLine1Label = "Description: Topology JSON is not loaded."
		detailLine2Label = "Deploy the topology file with the DLL."
		infoText = "Topology JSON is not loaded."
	ElseIf !_hasSnapshot
		detailTierLabel = "Tier: Snapshot"
		detailPerk = "Not available"
		detailStatusLabel = "Status: Waiting"
		detailLine1Label = "Description: No runtime snapshot is available yet."
		detailLine2Label = "Open the Destiny tree once after load."
		infoText = "No runtime snapshot is available yet."
	Else
		Int detailTierIndex = GetDetailTierIndex()
		If detailTierIndex >= 0
			detailLines = GetTierDescriptionLines(detailTierIndex)
			detailTierLabel = "Tier: " + _tierDisplayNames[detailTierIndex]
			detailPerk = _tierSelectedNames[detailTierIndex]
			detailStatusLabel = "Status: " + GetTierStatusLabel(detailTierIndex)
			detailLine1Label = "Description: " + detailLines[0]
			detailLine2Label = detailLines[1]
			detailLine3Label = detailLines[2]
			detailLine4Label = detailLines[3]
			infoText = _tierDescriptions[detailTierIndex]
		EndIf
	EndIf

	SetCursorFillMode(TOP_TO_BOTTOM)
	SetCursorPosition(0)

	AddHeaderOption("Current Build")
	If _tierCount <= 0
		AddTextOption("Selection Tiers", "Unavailable")
	Else
		Int i = 0
		While i < _tierCount
			_tierOptionIds[i] = AddTextOption(_tierDisplayNames[i], _tierSelectedNames[i])
			i += 1
		EndWhile
	EndIf

	AddEmptyOption()
	AddHeaderOption("Progress")
	_pointsRemainingOption = AddTextOption("Remaining Points", FormatInt(_pointsRemaining))
	_pointsSpentOption = AddTextOption("Points Spent", FormatInt(_pointsSpent))
	_pointsReceivedOption = AddTextOption("Points Received", FormatInt(_pointsReceived))
	_baselineRemainingOption = AddTextOption("Baseline Remaining", FormatInt(_baselineRemaining))
	_activeNodesOption = AddTextOption("Active Nodes", FormatInt(_activeNodeCount))
	_earnedNodesOption = AddTextOption("Earned Nodes", FormatInt(_earnedNodeCount))
	_updatedAtOption = AddTextOption("Updated At", GetUpdatedAtLabel())

	SetCursorPosition(1)
	AddHeaderOption("Selection Details")
	_detailTierOption = AddTextOption(detailTierLabel, "", OPTION_FLAG_DISABLED)
	_detailPerkOption = AddTextOption("Perk", detailPerk, OPTION_FLAG_DISABLED)
	_detailStatusOption = AddTextOption(detailStatusLabel, "", OPTION_FLAG_DISABLED)
	_detailLine1Option = AddTextOption(detailLine1Label, "", OPTION_FLAG_DISABLED)
	_detailLine2Option = AddTextOption(detailLine2Label, "", OPTION_FLAG_DISABLED)
	_detailLine3Option = AddTextOption(detailLine3Label, "", OPTION_FLAG_DISABLED)
	_detailLine4Option = AddTextOption(detailLine4Label, "", OPTION_FLAG_DISABLED)

	SetInfoText(infoText)
EndFunction

Int Function GetDetailTierIndex()
	If _selectedTierIndex >= 0 && _selectedTierIndex < _tierCount
		return _selectedTierIndex
	EndIf

	return GetDefaultTierIndex()
EndFunction

Int Function GetDefaultTierIndex()
	Int i = 0
	While i < _tierCount
		If _tierSelectedNames[i] != "None"
			return i
		EndIf
		i += 1
	EndWhile

	If _tierCount > 0
		return 0
	EndIf

	return -1
EndFunction

Int Function FindTierIndexByOption(Int a_option)
	Int i = 0
	While i < _tierCount
		If _tierOptionIds[i] == a_option
			return i
		EndIf
		i += 1
	EndWhile

	return -1
EndFunction

String Function GetTierStatusLabel(Int a_tierIndex)
	If !_hasSnapshot
		return "Waiting"
	EndIf

	If _tierSelectedNames[a_tierIndex] == "None"
		return "Not selected"
	EndIf

	If _tierSelectedEarned[a_tierIndex]
		return "Purchased"
	EndIf

	return "Active"
EndFunction

String Function GetUpdatedAtLabel()
	If _updatedAtUTC == ""
		return "Unavailable"
	EndIf
	return _updatedAtUTC
EndFunction

String Function FormatInt(Int a_value)
	return "" + a_value
EndFunction

String[] Function GetTierDescriptionLines(Int a_tierIndex)
	String[] lines = new String[4]
	If !_topologyLoaded
		lines[0] = "Topology JSON is not loaded."
		lines[1] = "Deploy the topology file with the DLL."
		return lines
	EndIf

	If !_hasSnapshot
		lines[0] = "No runtime snapshot is available yet."
		lines[1] = "Open the Destiny tree once after load."
		return lines
	EndIf

	If a_tierIndex < 0 || a_tierIndex >= _tierCount
		lines[0] = "No selection tier data is available."
		return lines
	EndIf

	return WrapDescriptionText(_tierDescriptions[a_tierIndex], 24, 4)
EndFunction

String[] Function WrapDescriptionText(String a_text, Int a_maxLineLength = 24, Int a_maxLines = 4)
	if a_maxLineLength <= 0
		a_maxLineLength = 24
	endif
	if a_maxLines <= 0
		a_maxLines = 4
	endif

	String[] lines = new String[4]
	if a_text == ""
		return lines
	endif

	String[] words = StringUtil.Split(a_text, " ")
	Int wordCount = words.Length
	Int lineIndex = 0
	Int wordIndex = 0
	while wordIndex < wordCount && lineIndex < a_maxLines
		String word = words[wordIndex]
		if word != ""
			if lines[lineIndex] == ""
				lines[lineIndex] = word
			else
				String candidate = lines[lineIndex] + " " + word
				if StringUtil.GetLength(candidate) <= a_maxLineLength
					lines[lineIndex] = candidate
				else
					lineIndex += 1
					if lineIndex >= a_maxLines
						return lines
					endif
					lines[lineIndex] = word
				endif
			endif
		EndIf
		wordIndex += 1
	endwhile

	return lines
EndFunction
