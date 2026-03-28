Scriptname SOS2VR_PerkTreeManager extends Quest

; Event filter
String Property SkillIdFilter = "Destiny" Auto
Bool Property FilterBySkillId = true Auto

; Scene placement
ObjectReference Property TreeEntryMarker Auto
ObjectReference Property TreeSpawnMarker Auto
Activator Property NodeControllerActivator Auto

; Return handling (set to XMarkerHeading base form)
Form Property ReturnMarkerBase Auto

; Optional UI
Message Property InvalidSkillMessage Auto
Message Property OpenFailedMessage Auto
Message Property TreeAlreadyOpenMessage Auto

; Safety checks while tree is open
Bool Property CloseOnDistance = true Auto
Float Property MaxDistanceFromEntry = 3072.0 Auto
Bool Property CloseOnCellChange = true Auto
Float Property SafetyUpdateInterval = 0.5 Auto
Bool Property AnchorPlayerToEntry = true Auto
Float Property MaxAnchorDistance = 1024.0 Auto
Bool Property UseSetDontMoveLock = true Auto
Bool Property DisableTAAWhileTreeOpen = true Auto
Bool Property EnableControllerPooling = true Auto
Bool Property PrewarmControllerOnInit = true Auto
Float Property PrewarmDelaySeconds = 2.0 Auto
Float Property OpenSettleWaitSeconds = 0.2 Auto
Bool Property SkipOpenSettleWaitWhenPrewarmed = true Auto

; Runtime state
ObjectReference Property ActiveControllerRef Auto Hidden
ObjectReference Property ReturnMarkerRef Auto Hidden
Bool Property IsTreeOpen = false Auto Hidden
Bool Property IsTransitioning = false Auto Hidden
String Property ActiveSkillId = "" Auto Hidden
Bool Property SavedTAAState = true Auto Hidden
Bool Property HasSavedTAAState = false Auto Hidden
Bool Property IsPrewarmPending = false Auto Hidden

Event OnInit()
	Debug.Trace("[CSFVR] PerkTreeManager.OnInit")
	ApplyRuntimeSettings()
	RegisterForOpenEvent()
	QueueControllerPrewarm()
EndEvent

Event OnPlayerLoadGame()
	Debug.Trace("[CSFVR] PerkTreeManager.OnPlayerLoadGame")
	ApplyRuntimeSettings()
	RegisterForOpenEvent()
	; Always re-enable controls on load in case we crashed while tree was open
	Game.EnablePlayerControls()
	Actor playerRef = Game.GetPlayer()
	if playerRef
		playerRef.SetDontMove(false)
	endif
	RestoreTreeTAAState()
	if IsTreeOpen
		Debug.Trace("[CSFVR] Tree was open on load, force-closing")
		CloseTreeInternal(true)
	endif
	QueueControllerPrewarm()
EndEvent

Function ApplyRuntimeSettings()
	Bool iniDisableTAA = SOS2VR_CustomSkills.GetDisableTAAWhileTreeOpen()
	DisableTAAWhileTreeOpen = iniDisableTAA
	Debug.Trace("[CSFVR] Runtime setting: DisableTAAWhileTreeOpen=" + iniDisableTAA)
EndFunction

Function RegisterForOpenEvent()
	UnregisterForModEvent("CSFVR_OpenPerkTree")
	RegisterForModEvent("CSFVR_OpenPerkTree", "OnCSFVROpenPerkTree")
	UnregisterForModEvent("CSFVR_RequestStatusRefresh")
	RegisterForModEvent("CSFVR_RequestStatusRefresh", "OnCSFVRRequestStatusRefresh")
	Debug.Trace("[CSFVR] Registered for CSFVR_OpenPerkTree event")
EndFunction

Event OnCSFVROpenPerkTree(String asEventName, String asSkillId, Float afArgNum, Form akSender)
	Debug.Trace("[CSFVR] OnCSFVROpenPerkTree received: skillId='" + asSkillId + "'")
	if !ShouldHandleSkill(asSkillId)
		Debug.Trace("[CSFVR] Skill filtered out: '" + asSkillId + "' vs filter '" + SkillIdFilter + "'")
		if InvalidSkillMessage
			InvalidSkillMessage.Show()
		endif
		return
	endif

	OpenTree(asSkillId)
EndEvent

Event OnCSFVRRequestStatusRefresh(String asEventName, String asArgString, Float afArgNum, Form akSender)
	RefreshStatusSnapshot()
EndEvent

Bool Function ShouldHandleSkill(String asSkillId)
	if !FilterBySkillId
		return true
	endif

	if SkillIdFilter == ""
		return true
	endif

	return asSkillId == SkillIdFilter
EndFunction

Function OpenTree(String asSkillId)
	Debug.Trace("[CSFVR] OpenTree called: skillId='" + asSkillId + "'")
	if IsTransitioning
		Debug.Trace("[CSFVR] OpenTree: already transitioning, aborting")
		return
	endif

	IsTransitioning = true
	IsPrewarmPending = false

	if IsTreeOpen
		Debug.Trace("[CSFVR] OpenTree: tree already open, closing first")
		if TreeAlreadyOpenMessage
			TreeAlreadyOpenMessage.Show()
		endif
		CloseTreeInternal(true)
	endif

	if !TreeEntryMarker
		Debug.Trace("[CSFVR] ERROR: TreeEntryMarker is None!")
	endif
	if !TreeSpawnMarker
		Debug.Trace("[CSFVR] ERROR: TreeSpawnMarker is None!")
	endif
	if !NodeControllerActivator
		Debug.Trace("[CSFVR] ERROR: NodeControllerActivator is None!")
	endif

	if !TreeEntryMarker || !TreeSpawnMarker || !NodeControllerActivator
		Debug.Trace("[CSFVR] OpenTree: missing required properties, aborting")
		if OpenFailedMessage
			OpenFailedMessage.Show()
		endif
		IsTransitioning = false
		return
	endif

	Actor playerRef = Game.GetPlayer()
	if !playerRef
		Debug.Trace("[CSFVR] ERROR: GetPlayer() returned None!")
		IsTransitioning = false
		return
	endif

	Debug.Trace("[CSFVR] Saving return marker")
	SaveReturnMarker(playerRef)

	; Freeze player before teleport to prevent falling during cell transition
	Debug.Trace("[CSFVR] Freezing player before teleport")
	Game.DisablePlayerControls(true, true, false, false, false, false, false, false)
	playerRef.SetDontMove(true)

	Debug.Trace("[CSFVR] Moving player to TreeEntryMarker")
	playerRef.MoveTo(TreeEntryMarker)

	; Wait for cross-cell transition to complete before spawning anything
	Debug.Trace("[CSFVR] Waiting for cell transition...")
	Int waitCount = 0
	while playerRef.GetParentCell() != TreeEntryMarker.GetParentCell() && waitCount < 100
		Utility.Wait(0.1)
		waitCount += 1
	endwhile

	if waitCount >= 100
		Debug.Trace("[CSFVR] ERROR: Cell transition timed out after 10 seconds!")
		Game.EnablePlayerControls()
		playerRef.SetDontMove(false)
		if ReturnMarkerRef
			playerRef.MoveTo(ReturnMarkerRef)
		endif
		CleanupReturnMarker()
		IsTransitioning = false
		return
	endif
	Debug.Trace("[CSFVR] Cell transition complete after " + (waitCount * 0.1) + " seconds")

	; Extra settle frame — let position sync
	SOS2VR_PerkNodeController pooledController = ActiveControllerRef as SOS2VR_PerkNodeController
	Bool isWarmOpen = pooledController != None && EnableControllerPooling && pooledController.IsInStandby && pooledController.HasUsableWarmPool()
	if !isWarmOpen || !SkipOpenSettleWaitWhenPrewarmed
		Float settleWait = OpenSettleWaitSeconds
		if settleWait > 0.0
			Debug.Trace("[CSFVR] OpenTree settle wait " + settleWait + "s")
			Utility.Wait(settleWait)
		endif
	endif

	SOS2VR_PerkNodeController controller = ResolveControllerRef(true)
	if !controller
		Debug.Trace("[CSFVR] ERROR: Failed to cast controller to SOS2VR_PerkNodeController!")
		if ActiveControllerRef
			ActiveControllerRef.DisableNoWait()
			ActiveControllerRef.Delete()
			ActiveControllerRef = None
		endif
		Game.EnablePlayerControls()
		playerRef.SetDontMove(false)
		if ReturnMarkerRef
			playerRef.MoveTo(ReturnMarkerRef)
		endif
		CleanupReturnMarker()
		if OpenFailedMessage
			OpenFailedMessage.Show()
		endif
		IsTransitioning = false
		return
	endif

	controller.UsePersistentPool = EnableControllerPooling
	if EnableControllerPooling
		Debug.Trace("[CSFVR] Opening pooled controller session")
		controller.OpenTreeSession(self, asSkillId)
	else
		Debug.Trace("[CSFVR] Opening controller via full initialize")
		controller.AssignManager(self, asSkillId)
		controller.InitializeTree()
	endif
	ApplyTreeTAAOverride()

	IsTreeOpen = true
	ActiveSkillId = asSkillId

	; Controls already disabled before teleport; no need to call again.

	Debug.Trace("[CSFVR] Tree open! Starting safety timer")
	RegisterForSingleUpdate(SafetyUpdateInterval)
	IsTransitioning = false
EndFunction

Function RequestClose()
	if IsTransitioning
		return
	endif

	IsTransitioning = true
	CloseTreeInternal(true)
	IsTransitioning = false
EndFunction

Function ForceCloseTree()
	CloseTreeInternal(true)
EndFunction

Function RefreshStatusSnapshot()
	SOS2VR_PerkNodeController controller = ResolveControllerRef(false)
	if controller && controller.RefreshStatusSnapshot()
		Debug.Trace("[CSFVR] Refreshed status snapshot from pooled controller")
		return
	endif

	SOS2VR_CustomSkills.ClearCurrentProgressSnapshot()
	Debug.Trace("[CSFVR] Cleared stale status snapshot")
EndFunction

Function CloseTreeInternal(Bool abTeleportPlayerBack)
	UnregisterForUpdate()
	Actor playerRef = Game.GetPlayer()
	RestoreTreeTAAState()

	; Re-enable player controls
	Debug.Trace("[CSFVR] Re-enabling player controls")
	Game.EnablePlayerControls()
	if playerRef
		playerRef.SetDontMove(false)
	endif

	if ActiveControllerRef
		SOS2VR_PerkNodeController controller = ActiveControllerRef as SOS2VR_PerkNodeController
		if controller
			controller.UsePersistentPool = EnableControllerPooling
			if EnableControllerPooling
				controller.EnterStandbyMode()
			else
				controller.TakeDown()
				ActiveControllerRef = None
			endif
		else
			ActiveControllerRef.DisableNoWait()
			ActiveControllerRef.Delete()
			ActiveControllerRef = None
		endif
	endif

	if abTeleportPlayerBack && ReturnMarkerRef && playerRef
		Debug.Trace("[CSFVR] Returning player to marker " + ReturnMarkerRef)
		playerRef.MoveTo(ReturnMarkerRef)
	endif

	CleanupReturnMarker()
	IsTreeOpen = false
	ActiveSkillId = ""
EndFunction

Function QueueControllerPrewarm()
	if !EnableControllerPooling || !PrewarmControllerOnInit
		return
	endif
	if IsTreeOpen || IsTransitioning
		return
	endif
	if !TreeSpawnMarker || !NodeControllerActivator
		Debug.Trace("[CSFVR] Prewarm skipped: missing TreeSpawnMarker/NodeControllerActivator")
		return
	endif

	Float prewarmDelay = PrewarmDelaySeconds
	if prewarmDelay < 0.1
		prewarmDelay = 0.1
	endif

	IsPrewarmPending = true
	Debug.Trace("[CSFVR] Queueing controller prewarm in " + prewarmDelay + " seconds")
	RegisterForSingleUpdate(prewarmDelay)
EndFunction

Function PrewarmControllerIfNeeded()
	if !IsPrewarmPending
		return
	endif
	IsPrewarmPending = false

	if !EnableControllerPooling || !PrewarmControllerOnInit
		return
	endif
	if IsTreeOpen || IsTransitioning
		return
	endif

	SOS2VR_PerkNodeController controller = ResolveControllerRef(true)
	if !controller
		Debug.Trace("[CSFVR] Prewarm skipped: unable to resolve controller")
		return
	endif

	controller.UsePersistentPool = true
	controller.PrewarmTreeSession(self, SkillIdFilter)
	Debug.Trace("[CSFVR] Controller prewarm complete")
EndFunction

SOS2VR_PerkNodeController Function ResolveControllerRef(Bool abAllowSpawn)
	if ActiveControllerRef
		SOS2VR_PerkNodeController existingController = ActiveControllerRef as SOS2VR_PerkNodeController
		if existingController
			return existingController
		endif

		ActiveControllerRef.DisableNoWait()
		ActiveControllerRef.Delete()
		ActiveControllerRef = None
	endif

	if !abAllowSpawn
		return None
	endif
	if !TreeSpawnMarker || !NodeControllerActivator
		return None
	endif

	Debug.Trace("[CSFVR] Spawning controller at TreeSpawnMarker")
	ActiveControllerRef = TreeSpawnMarker.PlaceAtMe(NodeControllerActivator)
	Debug.Trace("[CSFVR] Controller spawned: " + ActiveControllerRef)
	return ActiveControllerRef as SOS2VR_PerkNodeController
EndFunction

Function ApplyTreeTAAOverride()
	if !DisableTAAWhileTreeOpen
		return
	endif
	if HasSavedTAAState
		return
	endif

	SavedTAAState = SOS2VR_CustomSkills.GetTAAEnabled()
	HasSavedTAAState = true
	SOS2VR_CustomSkills.SetTAAEnabled(false)
	Debug.Trace("[CSFVR] TAA override applied (saved=" + SavedTAAState + ", new=false)")
EndFunction

Function RestoreTreeTAAState()
	if !DisableTAAWhileTreeOpen
		return
	endif
	if !HasSavedTAAState
		return
	endif

	SOS2VR_CustomSkills.SetTAAEnabled(SavedTAAState)
	Debug.Trace("[CSFVR] TAA restored to " + SavedTAAState)
	HasSavedTAAState = false
EndFunction

Function SaveReturnMarker(Actor akPlayer)
	CleanupReturnMarker()

	if ReturnMarkerBase && akPlayer
		; Keep this marker enabled so MoveTo reliably resolves its transform.
		ReturnMarkerRef = akPlayer.PlaceAtMe(ReturnMarkerBase, 1, false, false)
		Debug.Trace("[CSFVR] Return marker created: " + ReturnMarkerRef)
	endif
EndFunction

Function CleanupReturnMarker()
	if ReturnMarkerRef
		ReturnMarkerRef.DisableNoWait()
		ReturnMarkerRef.Delete()
		ReturnMarkerRef = None
	endif
EndFunction

Event OnUpdate()
	if IsPrewarmPending
		PrewarmControllerIfNeeded()
		if !IsTreeOpen
			return
		endif
	endif

	if !IsTreeOpen
		return
	endif

	Actor playerRef = Game.GetPlayer()
	if !playerRef
		Debug.Trace("[CSFVR] Safety: no player ref, closing")
		CloseTreeInternal(false)
		return
	endif

	if AnchorPlayerToEntry && TreeEntryMarker
		Float anchorDistance = playerRef.GetDistance(TreeEntryMarker)
		if anchorDistance > MaxAnchorDistance
			Debug.Trace("[CSFVR] Anchor snap: player drifted " + anchorDistance + ", moving back to tree entry")
			playerRef.MoveTo(TreeEntryMarker)
		endif
	endif

	Bool shouldClose = false
	String closeReason = ""

	if !ActiveControllerRef
		shouldClose = true
		closeReason = "controller ref is None"
	elseif CloseOnCellChange && TreeEntryMarker && (playerRef.GetParentCell() != TreeEntryMarker.GetParentCell())
		shouldClose = true
		closeReason = "cell changed"
	elseif CloseOnDistance && TreeEntryMarker && playerRef.GetDistance(TreeEntryMarker) > MaxDistanceFromEntry
		shouldClose = true
		closeReason = "too far (" + playerRef.GetDistance(TreeEntryMarker) + " > " + MaxDistanceFromEntry + ")"
	endif

	if shouldClose
		Debug.Trace("[CSFVR] Safety closing tree: " + closeReason)
		CloseTreeInternal(true)
	else
		RegisterForSingleUpdate(SafetyUpdateInterval)
	endif
EndEvent
