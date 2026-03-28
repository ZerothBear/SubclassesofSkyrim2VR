Scriptname dar_sostreescript extends ActiveMagicEffect

GlobalVariable Property SoSPerkPoints Auto
GlobalVariable Property SoSPerkPointsEarned Auto
GlobalVariable Property SoSMaxPerkPoints Auto
FormList Property PerkArray Auto
Message Property mDestiny Auto
Message Property mYesNo Auto
MiscObject Property Gold Auto
Int Property GoldRequirement Auto
Perk PerkToRemove

Event OnEffectStart(Actor akTarget, Actor akCaster)
	PerkIncrease(akTarget)
	Int MenuMessage = mDestiny.Show()
	If MenuMessage == 0
		SOS2VR_CustomSkills.OpenCustomSkillMenu("Destiny")
	ElseIf MenuMessage == 1
		GoldRequirement = CostCalculation(akCaster, GoldRequirement)
		Int ResetMessage = mYesNo.Show(GoldRequirement)
		If ResetMessage == 0
			PerkRemoval(akCaster, GoldRequirement)
		EndIf
	EndIf
EndEvent

Int Function CostCalculation(Actor akActor, Int iGold)
	Debug.Notification("Calculating Cost")
	Int pMult = 0
	Int iItemPre = 0
	While iItemPre < PerkArray.GetSize()
		PerkToRemove = PerkArray.GetAt(iItemPre) as Perk
		If akActor.HasPerk(PerkToRemove)
			pMult = pMult + 1
		EndIf
		iItemPre = iItemPre + 1
	EndWhile
	Int iGoldCost = iGold * pMult
	Return iGoldCost
EndFunction

Function PerkRemoval(Actor akActor, Int iGold)
	If akActor.GetGoldAmount() >= iGold
		akActor.RemoveItem(Gold, iGold)
		Int iItem = 0
		While iItem < PerkArray.GetSize()
			PerkToRemove = PerkArray.GetAt(iItem) as Perk
			If akActor.HasPerk(PerkToRemove)
				akActor.RemovePerk(PerkToRemove)
				SoSPerkPoints.SetValue(SoSPerkPoints.GetValue() + 1.0)
			EndIf
			iItem = iItem + 1
		EndWhile
		Debug.Notification("Destiny perks refunded")
	Else
		Debug.Notification("Not enough Gold, " + iGold + " required.")
	EndIf
EndFunction

Function PerkIncrease(Actor akActor)
	Float PlayerLevel = Math.Floor((akActor.GetLevel() as Float) / 5.0) as Float
	While (PlayerLevel >= SoSPerkPointsEarned.GetValue()) && (SoSMaxPerkPoints.GetValue() > SoSPerkPointsEarned.GetValue())
		SoSPerkPoints.SetValue(SoSPerkPoints.GetValue() + 1.0)
		SoSPerkPointsEarned.SetValue(SoSPerkPointsEarned.GetValue() + 1.0)
		Debug.Notification("Destiny Skill point earned")
	EndWhile
EndFunction
