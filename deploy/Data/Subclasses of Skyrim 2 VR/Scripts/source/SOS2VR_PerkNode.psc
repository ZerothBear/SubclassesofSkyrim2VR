Scriptname SOS2VR_PerkNode extends ObjectReference

SOS2VR_PerkNodeController Property Controller Auto Hidden
Int Property NodeIndex = -1 Auto Hidden
Int Property ParentNodeIndex = -1 Auto Hidden
GlobalVariable Property RankGlobal Auto Hidden
GlobalVariable Property MaxRankGlobal Auto Hidden
Int Property MaxRankValue = 0 Auto Hidden
GlobalVariable Property PerkPointsGlobal Auto Hidden
Message Property PerkDescription Auto Hidden
Message Property SkillDescription Auto Hidden
Message Property LockedMessage Auto Hidden
Message Property ConfirmMessage Auto Hidden
Bool Property IsExitNode = false Auto Hidden
Bool Property IsInitialized = false Auto Hidden

Function InitializeNode(SOS2VR_PerkNodeController akController, Int aiNodeIndex, Int aiParentNodeIndex, GlobalVariable akRankGlobal, GlobalVariable akMaxRankGlobal, Int aiMaxRankValue, GlobalVariable akPerkPointsGlobal, Message akPerkDescription, Message akSkillDescription, Message akLockedMessage, Message akConfirmMessage, Bool abIsExitNode = false)
	Debug.Trace("[CSFVR] PerkNode.InitializeNode: index=" + aiNodeIndex + " exit=" + abIsExitNode)
	Controller = akController
	NodeIndex = aiNodeIndex
	ParentNodeIndex = aiParentNodeIndex
	RankGlobal = akRankGlobal
	MaxRankGlobal = akMaxRankGlobal
	if aiMaxRankValue > 0
		MaxRankValue = aiMaxRankValue
	else
		MaxRankValue = 0
	endif
	PerkPointsGlobal = akPerkPointsGlobal
	PerkDescription = akPerkDescription
	SkillDescription = akSkillDescription
	LockedMessage = akLockedMessage
	ConfirmMessage = akConfirmMessage
	IsExitNode = abIsExitNode
	IsInitialized = true

	if !IsExitNode && GetCurrentRank() > 0
		self.PlayAnimation("OwnedWild")
	endif
EndFunction

Function ClearRuntimeData()
	Controller = None
	MaxRankValue = 0
	IsInitialized = false
EndFunction

Event OnLoad()
	; Force activation enabled in case the base form or prior state blocked it.
	self.BlockActivation(false)
	Debug.Trace("[CSFVR] PerkNode.OnLoad: nodeIndex=" + NodeIndex + " initialized=" + IsInitialized)
EndEvent

Event OnActivate(ObjectReference akActionRef)
	Debug.Trace("[CSFVR] PerkNode.OnActivate: nodeIndex=" + NodeIndex + " by " + akActionRef)
	HandleActivationInternal(akActionRef)
EndEvent

Function ActivateFromController(ObjectReference akActionRef)
	Debug.Trace("[CSFVR] PerkNode.ActivateFromController: nodeIndex=" + NodeIndex + " by " + akActionRef)
	HandleActivationInternal(akActionRef)
EndFunction

Function HandleActivationInternal(ObjectReference akActionRef)
	Actor playerRef = Game.GetPlayer()
	if !playerRef || akActionRef != playerRef
		return
	endif

	if !IsInitialized
		Debug.Trace("[CSFVR] PerkNode.OnActivate: not initialized, ignoring")
		return
	endif

	if IsExitNode
		HandleExitActivation()
	else
		HandlePerkActivation()
	endif
EndFunction

Function HandleExitActivation()
	Bool shouldClose = true

	if PerkDescription
		Int result = PerkDescription.Show()
		if result != 0
			shouldClose = false
		endif
	endif

	if shouldClose && Controller
		Controller.RequestClose()
	endif
EndFunction

Function HandlePerkActivation()
	if !Controller
		return
	endif

	Int currentRank = GetCurrentRank()
	Int maxRank = GetMaxRank()
	Bool alreadyActivated = currentRank > 0
	Bool belowMaxRank = currentRank < maxRank
	Bool hasPoints = GetAvailablePoints() > 0
	Bool nodeUnlocked = true

	; Prefer controller-side unlock logic so branch/graph rules are centralized.
	if Controller
		nodeUnlocked = Controller.IsNodeUnlocked(NodeIndex)
	elseif ParentNodeIndex >= 0
		nodeUnlocked = false
	endif

	Int selectedButton = 0
	if PerkDescription
		selectedButton = PerkDescription.Show()
	endif

	; Requested UI flow:
	; - unpurchased: button #0 activates perk, button #1 exits
	; - purchased: description is view-only, then exit
	if alreadyActivated
		return
	endif

	if selectedButton == 0
		Bool eligibleForIncrease = belowMaxRank && hasPoints && nodeUnlocked
		if eligibleForIncrease
			IncreasePerkRank()
		elseif LockedMessage
			LockedMessage.Show()
		endif
	endif
EndFunction

Function IncreasePerkRank()
	Int currentRank = GetCurrentRank()
	Int maxRank = GetMaxRank()

	if currentRank >= maxRank
		return
	endif

	if GetAvailablePoints() <= 0
		return
	endif

	if Controller
		if !Controller.CanPurchaseNode(NodeIndex)
			return
		endif
	elseif ParentNodeIndex >= 0
		return
	endif

	if RankGlobal
		RankGlobal.SetValueInt(currentRank + 1)
	endif

	if PerkPointsGlobal
		Int nextPoints = PerkPointsGlobal.GetValueInt() - 1
		if nextPoints < 0
			nextPoints = 0
		endif
		PerkPointsGlobal.SetValueInt(nextPoints)
	endif

	self.PlayAnimation("OwnedWild")

	if Controller
		Controller.OnNodePurchased(NodeIndex)
	endif
EndFunction

Int Function GetCurrentRank()
	if RankGlobal
		return RankGlobal.GetValueInt()
	endif
	return 0
EndFunction

Int Function GetMaxRank()
	if MaxRankValue > 0
		return MaxRankValue
	endif
	if MaxRankGlobal
		Int maxRank = MaxRankGlobal.GetValueInt()
		if maxRank > 0
			return maxRank
		endif
	endif
	return 1
EndFunction

Int Function GetAvailablePoints()
	if PerkPointsGlobal
		return PerkPointsGlobal.GetValueInt()
	endif
	return 0
EndFunction
