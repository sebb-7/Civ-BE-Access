# Civilization: Beyond Earth — UI audit

Machine-generated **UI/FrontEnd**, **UI/InGame**, **UI/Shared** (when present); each folder finishes with **orphan XML** stubs (matching-basename Lua missing).

**Steam path:** `C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\UI`  
**Click handlers:** Lua `:RegisterCallback(` only (Firaxis activation / mouse click path). **Control IDs:** every `ID`/`Id`/`id` attribute instance in sibling XML (`id=` wording in Firaxis).

---

## ContentSwitch (FrontEnd)
**File:** UI/FrontEnd/ContentSwitch.lua
**XML:** UI/FrontEnd/ContentSwitch.xml

### Controls
- ContentSwitchBox — Box
- Message — Label

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## Credits (FrontEnd)
**File:** UI/FrontEnd/Credits.lua
**XML:** UI/FrontEnd/Credits.xml

### Controls
- Spacer — Box
- Text — Label
- Text — Label
- Text — Label
- Text — Label
- BGBlock — Box
- SlideAnim — SlideAnim
- CreditsBox — Box
- BackButton — GridButton
- MajorScroll — ScrollPanel
- SlideAnim — SlideAnim
- CreditsList — Stack

### Click Handlers
- OnBack() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ExitConfirm (FrontEnd)
**File:** UI/FrontEnd/ExitConfirm.lua
**XML:** UI/FrontEnd/ExitConfirm.xml

### Controls
- ExitConfirm — Box
- Message — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnYes() → triggered by Yes
- OnNo() → triggered by No

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.UserRequestClose.Add(OnExitGame)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## FrontEnd (FrontEnd)
**File:** UI/FrontEnd/FrontEnd.lua
**XML:** UI/FrontEnd/FrontEnd.xml

### Controls
- LegalScreen — LuaContext
- MainMenu — LuaContext
- ContentSwitch — LuaContext
- AtlasLogo — Image

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## FrontEndPopup (FrontEnd)
**File:** UI/FrontEnd/FrontEndPopup.lua
**XML:** UI/FrontEnd/FrontEndPopup.xml

### Controls
- PopupText — Label
- CloseButton — GridButton

### Click Handlers
- OnBack() → triggered by BackButton
- OnBack() → triggered by CloseButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.FrontEndPopup.Add(OnFrontEndPopup)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## AdvancedSetup (FrontEnd)
**File:** UI/FrontEnd/GameSetup/AdvancedSetup.lua
**XML:** UI/FrontEnd/GameSetup/AdvancedSetup.xml

### Controls
- Root — Container
- Grid — Grid
- CivPulldown — PullDown
- CivNumberIndex — Label
- Button — GridButton
- TeamPullDown — PullDown
- TeamLabel — Label
- Icon — Image
- RemoveButton — TextButton
- PlayerNameLabel — Label
- GameOptionRoot — CheckBox
- DropDownOptionRoot — Container
- OptionName — Label
- OptionDropDown — PullDown
- MainGrid — Grid
- BackButton — Button
- InnerGridBG — Grid
- TitleLabel — Label
- CivCount — Label
- OptionsScrollPanel — ScrollPanel
- GameOptionsFullStack — Stack
- SelectColonists — PullDown
- SelectSpacecraft — PullDown
- SelectCargo — PullDown
- DropDownOptionsStack — Stack
- MapTypePullDown — PullDown
- MapSizePullDown — PullDown
- MapTerrainPullDown — PullDown
- HandicapPullDown — PullDown
- GameSpeedPullDown — PullDown
- VictoryConditionsStack — Stack
- MaxTurnStack — Stack
- MaxTurnsCheck — CheckBox
- MaxTurnsEditbox — Box
- MaxTurnsEdit — EditBox
- GameOptionsStack — Stack
- HumanGrid — Box
- EditButton — TextButton
- RemoveButton — TextButton
- TeamPullDown — PullDown
- TeamLabel — Label
- Icon — Image
- CivPulldown — PullDown
- CivNumberIndex — Label
- Button — GridButton
- CivName — Label
- UnknownPlayers — Box
- ListingScrollPanel — ScrollPanel
- SlotStack — Stack
- AddAIButton — GridButton
- DefaultButton — GridButton
- StartButton — GridButton
- SetCivNames — LuaContext
- WarningDialog — Box
- WarningDialogCancel — GridButton
- WarningDialogOk — GridButton

### Click Handlers
- (anonymous function) → triggered by controlTable.Button
- (anonymous function) → triggered by controlTable.RemoveButton
- (anonymous function) → triggered by MaxTurnsCheck
- (anonymous function) → triggered by pullDownButton
- (anonymous function) → triggered by EditButton
- OnCancelEditPlayerDetails() → triggered by RemoveButton
- OnAdAIClicked() → triggered by AddAIButton
- OnBackClicked() → triggered by BackButton
- OnStartClicked() → triggered by StartButton
- OnWarningOkClicked() → triggered by WarningDialogOk
- OnWarningCancelClicked() → triggered by WarningDialogCancel
- OnDefaultsClicked() → triggered by DefaultButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SystemUpdateUI.Add(OnUpdateUI)
- Events.AfterModsActivate.Add(function() PerformFullSync(); end)
- Events.AfterModsDeactivate.Add(function() PerformFullSync(); end)
- Events.My2KActivate.Add(function(activated) PerformFullSync(); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")

---

## GameSetupScreen (FrontEnd)
**File:** UI/FrontEnd/GameSetup/GameSetupScreen.lua
**XML:** UI/FrontEnd/GameSetup/GameSetupScreen.xml

### Controls
- CivBELogo — Image
- AlphaAnim — AlphaAnim
- BackButton — Button
- TitleLabel — Label
- MainStack — Stack
- DifficultyLabel — Label
- DifficultyPull — PullDown
- SpeedLabel — Label
- SpeedPull — PullDown
- MapSizeLabel — Label
- MapSizePull — PullDown
- AcceptButton — GridButton
- PreGameScreen — LuaContext

### Click Handlers
- OnBack() → triggered by BackButton
- OnAccept() → triggered by AcceptButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("LoadoutUtils")
- include("SeededStartCommon")

---

## LoadoutUtils (FrontEnd)
**File:** UI/FrontEnd/GameSetup/LoadoutUtils.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## SeededStartCommon (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SeededStartCommon.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## SelectCargo (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectCargo.lua
**XML:** UI/FrontEnd/GameSetup/SelectCargo.xml

### Controls
- ScrollPanel — ScrollPanel
- Stack — Stack
- Content — Container
- Button — GridButton
- Highlight — Grid
- Portrait — Image
- NameLabel — Label
- DescriptionLabel — Label
- CheckMark — Image
- SelectButton — GridButton

### Click Handlers
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Button
- OnAcceptSelectedCargo() → triggered by SelectButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")
- include("IconSupport")
- include("UIExtras")
- include("SeededStartCommon")

---

## SelectColonists (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectColonists.lua
**XML:** UI/FrontEnd/GameSetup/SelectColonists.xml

### Controls
- ScrollPanel — ScrollPanel
- Stack — Stack
- Content — Container
- Button — GridButton
- Highlight — Grid
- Portrait — Image
- NameLabel — Label
- DescriptionLabel — Label
- CheckMark — Image
- SelectButton — GridButton

### Click Handlers
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Button
- OnAcceptSelectedColonists() → triggered by SelectButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")
- include("IconSupport")
- include("UIExtras")
- include("SeededStartCommon")

---

## SelectDifficulty (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectDifficulty.lua
**XML:** UI/FrontEnd/GameSetup/SelectDifficulty.xml

### Controls
- Button — Button
- Icon — Image
- Name — Label
- Help — Label
- ScrollPanel — ScrollPanel
- Stack — Stack
- BackButton — Button

### Click Handlers
- OnBack() → triggered by BackButton
- DifficultySelected() → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## SelectGameSpeed (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectGameSpeed.lua
**XML:** UI/FrontEnd/GameSetup/SelectGameSpeed.xml

### Controls
- Button — Button
- Icon — Image
- Name — Label
- Help — Label
- ScrollPanel — ScrollPanel
- Stack — Stack
- BackButton — Button

### Click Handlers
- OnBack() → triggered by BackButton
- SpeedSelected() → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## SelectMapSize (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectMapSize.lua
**XML:** UI/FrontEnd/GameSetup/SelectMapSize.xml

### Controls
- Root — Box
- Button — Button
- Icon — Image
- Name — Label
- Help — Label
- ScrollPanel — ScrollPanel
- Stack — Stack
- BackButton — Button

### Click Handlers
- OnBack() → triggered by BackButton
- SizeSelected() → triggered by g_RandomSizeControl.Button
- SizeSelected() → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## SelectMapType (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectMapType.lua
**XML:** UI/FrontEnd/GameSetup/SelectMapType.xml

### Controls
- Root — Box
- Button — Button
- Icon — Image
- Name — Label
- ScrollPanel — ScrollPanel
- Stack — Stack
- CloseButton — Button

### Click Handlers
- OnBack() → triggered by CloseButton
- (anonymous function) → triggered by item.Button
- v.Callback() → triggered by item.Button
- (anonymous function) → triggered by item.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.My2KActivate.Add(function(activate) Refresh(); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## SelectPlanet (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectPlanet.lua
**XML:** UI/FrontEnd/GameSetup/SelectPlanet.xml

### Controls
- ScrollPanel — ScrollPanel
- Stack — Stack
- Content — Container
- Button — GridButton
- Highlight — Grid
- Icon — Image
- Name — Label
- CheckMark — Image
- MapTypeLabel — Label
- DescriptionLabel — Label
- SelectButton — GridButton
- NextButton — Label

### Click Handlers
- (anonymous function) → triggered by item.Button
- (anonymous function) → triggered by item.Button
- (anonymous function) → triggered by item.Button
- OnAcceptSelectedPlanet() → triggered by SelectButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.My2KActivate.Add(function(activate) Refresh(); end)
- LuaEvents.PlanetSelected.Add(OnPlanetSelected)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")
- include("IconSupport")
- include("UIExtras")

---

## SelectSpacecraft (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectSpacecraft.lua
**XML:** UI/FrontEnd/GameSetup/SelectSpacecraft.xml

### Controls
- ScrollPanel — ScrollPanel
- Stack — Stack
- Content — Container
- Button — GridButton
- Highlight — Grid
- Portrait — Image
- NameLabel — Label
- DescriptionLabel — Label
- CheckMark — Image
- SelectButton — GridButton

### Click Handlers
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Button
- OnAcceptSelectedSpacecraft() → triggered by SelectButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")
- include("IconSupport")
- include("UIExtras")
- include("SeededStartCommon")

---

## SelectSponsor (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SelectSponsor.lua
**XML:** UI/FrontEnd/GameSetup/SelectSponsor.xml

### Controls
- ScrollPanel — ScrollPanel
- Stack — Stack
- Content — Container
- Button — GridButton
- Highlight — Grid
- Portrait — Image
- NameLabel — Label
- DescriptionLabel — Label
- CheckMark — Image
- SelectButton — GridButton

### Click Handlers
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Button
- OnAcceptSelectedSponsor() → triggered by SelectButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.AfterModsActivate.Add(function() g_bRefreshCivs = true; end)
- Events.AfterModsDeactivate.Add(function() g_bRefreshCivs = true; end)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UniqueBonuses")
- include("InstanceManager")
- include("LoadoutUtils")
- include("IconSupport")
- include("UIExtras")
- include("SeededStartCommon")

---

## SetCivNames (FrontEnd)
**File:** UI/FrontEnd/GameSetup/SetCivNames.lua
**XML:** UI/FrontEnd/GameSetup/SetCivNames.xml

### Controls
- Background — Box
- BackgroundBox — Grid
- Title — Label
- Stack — Stack
- NickNameEditbox — Grid
- NickName — Label
- EditNickName — EditBox
- LeaderName — Label
- EditCivLeader — EditBox
- CivName — Label
- EditCivName — EditBox
- CivShortName — Label
- EditCivShortName — EditBox
- CivAdjective — Label
- EditCivAdjective — EditBox
- PasswordStack — Stack
- UsePasswordCheck — CheckBox
- PasswordTextStack — Stack
- PasswordName — Label
- EditPassword — EditBox
- RetypePasswordName — Label
- EditRetypePassword — EditBox
- CancelButton — GridButton
- AcceptButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton
- OnAccept() → triggered by AcceptButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.SetCivNameEditSlot.Add(function(iSlot) if(iSlot > -1 ) then g_EditSlot = iSlot; LoadDefaults(); end end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## UniqueBonuses (FrontEnd)
**File:** UI/FrontEnd/GameSetup/UniqueBonuses.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")

---

## LegalScreen (FrontEnd)
**File:** UI/FrontEnd/LegalScreen.lua
**XML:** UI/FrontEnd/LegalScreen.xml

### Controls
- EULAText — Label
- ContinueButton — Button

### Click Handlers
- (anonymous function) → triggered by ContinueButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## LoadMenu (FrontEnd)
**File:** UI/FrontEnd/LoadMenu.lua
**XML:** UI/FrontEnd/LoadMenu.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- ButtonText — Label
- Label — Label
- BGBlock — Box
- AlphaAnim — AlphaAnim
- CloseButton — Button
- Delete — GridButton
- DeleteLabel — Label
- StartButton — GridButton
- StartButtonLabel — Label
- AutoCheck — CheckBox
- CloudCheck — CheckBox
- SortByPullDown — PullDown
- NoGames — Label
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- DetailsBox — Box
- SaveFileName — Label
- Message — Label
- GameDetailsStack — Stack
- LeaderName — Label
- SponsorName — Label
- TimeSaved — Label
- CurrentTurn — Label
- GameType — Label
- GameInfo — Stack
- CivIcon — Image
- TypeLabel — Label
- SizeLabel — Label
- DifficultyName — Label
- DifficultyLabel — Label
- SpeedName — Label
- SpeedLabel — Label
- ShowDLCButton — GridButton
- DLCtext — Label
- ShowModsButton — TextButton
- DeleteConfirm — Box
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton
- ReferencedPackagesWindow — Box
- ReferencedPackagesPrompt — Label
- ReferencedPackagesScrollPanel — ScrollPanel
- ReferencedPackagesStack — Stack
- CloseReferencedPackagesButton — GridButton

### Click Handlers
- OnStartButton() → triggered by StartButton
- OnDelete() → triggered by Delete
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- OnBack() → triggered by CloseButton
- (anonymous function) → triggered by ShowModsButton
- (anonymous function) → triggered by ShowDLCButton
- (anonymous function) → triggered by CloseReferencedPackagesButton
- SetSelected() → triggered by controlTable.Button
- SetSelected() → triggered by controlTable.Button
- (anonymous function) → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("SupportFunctions")
- include("UniqueBonuses")
- include("MapUtilities")

---

## LoadReplayMenu (FrontEnd)
**File:** UI/FrontEnd/LoadReplayMenu.lua
**XML:** UI/FrontEnd/LoadReplayMenu.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- ButtonText — Label
- Label — Label
- BGBlock — Box
- MainSelection — Container
- BackButton — Button
- DeleteButton — GridButton
- SelectReplayButton — GridButton
- SortByPullDown — PullDown
- NoGames — Label
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- DetailsBox — Box
- SaveFileName — Label
- Message — Label
- LeaderName — Label
- SponsorName — Label
- TimeSaved — Label
- CurrentTurn — Label
- GameType — Label
- GameInfo — Stack
- CivIcon — Image
- TypeLabel — Label
- SizeLabel — Label
- DifficultyName — Label
- DifficultyLabel — Label
- SpeedName — Label
- SpeedLabel — Label
- ShowDLCButton — GridButton
- ShowModsButton — TextButton
- DeleteConfirm — Box
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton
- ReferencedPackagesWindow — Box
- ReferencedPackagesPrompt — Label
- ReferencedPackagesScrollPanel — ScrollPanel
- ReferencedPackagesStack — Stack
- CloseReferencedPackagesButton — GridButton
- ReplayViewer — LuaContext

### Click Handlers
- OnSelectReplay() → triggered by SelectReplayButton
- OnDelete() → triggered by DeleteButton
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- OnBack() → triggered by BackButton
- (anonymous function) → triggered by ShowModsButton
- (anonymous function) → triggered by ShowDLCButton
- (anonymous function) → triggered by CloseReferencedPackagesButton
- SetSelected() → triggered by controlTable.Button
- (anonymous function) → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.ReplayLoaded.Add(OnReplayLoaded)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("SupportFunctions")
- include("UniqueBonuses")
- include("MapUtilities")

---

## LoadScreen (FrontEnd)
**File:** UI/FrontEnd/LoadScreen.lua
**XML:** UI/FrontEnd/LoadScreen.xml

### Controls
- AllAlphaAnim — AlphaAnim
- BackgroundAlphaAnim — AlphaAnim
- BackgroundImage — Image
- TextBacking — Grid
- BackgroundText — Label
- PrologueContainer — Container
- Title — Label
- TextContainer — Grid
- Info1 — Label
- PrologueImage — Image
- AffinityInfo — Container
- PurityTitle — Label
- SupremacyTitle — Label
- HarmonyTitle — Label
- PurityInfo — Label
- SupremacyInfo — Label
- HarmonyInfo — Label
- PrologueButton — GridButton
- ActivateContainer — Container
- ActivateButton — Button
- IntroContainer — Container
- TutorialRecommendation — Image
- TutorialLevelPull — PullDown
- DontShowAdvisorIntroCheckBox — CheckBox
- IntroPlayButton — GridButton
- IntroGuidedTourButton — GridButton

### Click Handlers
- OnActivateButtonClicked() → triggered by ActivateButton
- OnIntroPlayButtonClicked() → triggered by IntroPlayButton
- OnIntroGuidedTourButtonClicked() → triggered by IntroGuidedTourButton
- OnPrologueButtonClicked() → triggered by PrologueButton

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.SequenceGameInitComplete.Add(OnSequenceGameInitComplete)
- LuaEvents.TechTree_OnDoneLoading.Add(OnTechTreeDoneLoading)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("UniqueBonuses")
- include("VoiceChatLogic")
- include("GameplayUtilities")

---

## LoadTutorial (FrontEnd)
**File:** UI/FrontEnd/LoadTutorial.lua
**XML:** UI/FrontEnd/LoadTutorial.xml

### Controls
- Button — GridButton
- NotCompletedIcon — Image
- CompletedIcon — Image
- SelectHighlight — AlphaAnim
- BackButton — GridButton
- StartButton — GridButton
- LearnButton — GridButton
- LearnSelectHighlight — AlphaAnim
- LoadFileButtonStack — Stack
- ScrollPanel — ScrollPanel
- LargeMapImage — Image
- TutorialIcon0 — Image
- TutorialIcon1 — Box
- TutorialIcon2 — Box
- TutorialIcon3 — Box
- TutorialIcon4 — Box
- TutorialIcon5 — Box
- TutorialNumber — Label
- TutorialTitle — Label
- TutorialDesc — Label

### Click Handlers
- OnBack() → triggered by BackButton
- OnStart() → triggered by StartButton
- (anonymous function) → triggered by LearnButton
- (anonymous function) → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## MainMenu (FrontEnd)
**File:** UI/FrontEnd/MainMenu.lua
**XML:** UI/FrontEnd/MainMenu.xml

### Controls
- CivBELogo — Image
- FirstShowDelay — AlphaAnim
- SinglePlayerSlide — SlideAnim
- SinglePlayerAlpha — AlphaAnim
- MultiPlayerSlide — SlideAnim
- MultiPlayerAlpha — AlphaAnim
- ModsSlide — SlideAnim
- ModsAlpha — AlphaAnim
- OptionsSlide — SlideAnim
- OptionsAlpha — AlphaAnim
- OtherSlide — SlideAnim
- OtherAlpha — AlphaAnim
- DLCSlide — SlideAnim
- DLCAlpha — AlphaAnim
- ExitSlide — SlideAnim
- ExitAlpha — AlphaAnim
- ButtonsFadeIn — AlphaAnim
- SinglePlayerButton — Button
- MultiplayerButton — Button
- ModsButton — Button
- OptionsButton — Button
- OtherButton — Button
- DLCButton — Button
- ExitButton — Button
- My2KLogin — Button
- MOTD_Stack — Stack
- MOTD_TitleBox — Box
- MOTD_Title_Background — Image
- MOTD_Title — Label
- MOTD_Message — Label
- DriverNagMessage — Label
- VersionNumber — Label
- TouchHelpButton — Button
- OptionsMenu_FrontEnd — LuaContext
- SinglePlayerScreen — LuaContext
- MultiplayerSelectScreen — LuaContext
- ModsEULAScreen — LuaContext
- Other — LuaContext
- JoinScreen — LuaContext
- StagingRoomScreen — LuaContext
- PremiumContentScreen — LuaContext
- DedicatedServerScreen — LuaContext
- TouchControlsMenu — LuaContext
- My2K — LuaContext
- FiraxisLiveMessaging — LuaContext

### Click Handlers
- SinglePlayerClick() → triggered by SinglePlayerButton
- MultiplayerClick() → triggered by MultiplayerButton
- ModsButtonClick() → triggered by ModsButton
- UITestRClick() → triggered by OptionsButton
- OptionsClick() → triggered by OptionsButton
- OtherClick() → triggered by OtherButton
- OnDLCClick() → triggered by DLCButton
- OnMy2KClick() → triggered by My2KLogin
- OnExitGame() → triggered by ExitButton
- OnTouchHelpButton() → triggered by TouchHelpButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SystemUpdateUI.Add(OnSystemUpdateUI)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("MPGameDefaults")

---

## CustomMod (FrontEnd)
**File:** UI/FrontEnd/Modding/CustomMod.lua
**XML:** UI/FrontEnd/Modding/CustomMod.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- BackButton — GridButton
- StartButton — GridButton
- NoGames — Label
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- DetailsBackgroundImage — Image
- Title — Label
- ListingScrollPanel — ScrollPanel
- SlotStack — Stack
- MapDesc — Label
- ModdingScenarioSetupScreen — LuaContext

### Click Handlers
- (anonymous function) → triggered by StartButton
- OnBack() → triggered by BackButton
- SetSelected() → triggered by controlTable.Button

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## EULA (FrontEnd)
**File:** UI/FrontEnd/Modding/EULA.lua
**XML:** UI/FrontEnd/Modding/EULA.xml

### Controls
- EULAText — Label
- AcceptButton — GridButton
- DeclineButton — GridButton
- ModsBrowser — LuaContext

### Click Handlers
- OnAccept() → triggered by policy.
Controls.AcceptButton
- NavigateBack() → triggered by DeclineButton

### Show/Hide
- ContextPtr:SetShowHideHandler(function(isHide) --UNCOMMENT THIS BLOCK IF YOU WISH TO ONLY --SHOW THE EULA ONCE PER APPLICATION RUN --if not isHide and g_HasAcceptedEULA then -- NavigateForward(); --end --if(not isHide and g_Que…)

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## InstalledPanel (FrontEnd)
**File:** UI/FrontEnd/Modding/InstalledPanel.lua
**XML:** UI/FrontEnd/Modding/InstalledPanel.xml

### Controls
- Button — Button
- SelectHighlight — AlphaAnim
- Title — Label
- Rating — Label
- ProgressBarGrid — Grid
- ProgressBar — Image
- StatusLabel — Label
- RedStatusLabel — Label
- EnableButton — Button
- DisableButton — Button
- UpdateButton — GridButton
- Teaser — Label
- Label — Label
- Label — Label
- Label — Label
- ListingsPanel — Box
- ListingsEmpty — Box
- ListingsResults — Container
- SortbyName — TextButton
- SortbyNameImage — Image
- SortByEnabled — TextButton
- SortbyEnabledImage — Image
- ListingScrollPanel — ScrollPanel
- ListingStack — Stack
- DetailsResults — Box
- SelectedModName — Label
- SelectedModID — Label
- DescriptionScrollPanel — ScrollPanel
- DetailsBox — Box
- DetailLabelsStack — Stack
- DetailValuesStack — Stack
- SelectedModDescription — Label
- DetailsDependentModStack — Stack
- DeleteConfirm — Box
- ConfirmText — Label
- EffectedModsElements — Box
- EffectedModsLabel — Label
- DependentModScroll — ScrollPanel
- DependentModStack — Stack
- DeleteUserData — CheckBox
- Yes — GridButton
- No — GridButton
- Label — Label

### Click Handlers
- (anonymous function) → triggered by updateBtn
- (anonymous function) → triggered by disableBtn
- (anonymous function) → triggered by enableBtn
- (anonymous function) → triggered by listing.Button
- OnListingMouseEnter() → triggered by listing.Button
- OnListingMouseExit() → triggered by listing.Button
- (anonymous function) → triggered by Yes
- (anonymous function) → triggered by No
- (anonymous function) → triggered by SortbyName
- (anonymous function) → triggered by SortByEnabled
- (anonymous function) → triggered by Yes
- (anonymous function) → triggered by No
- (anonymous function) → triggered by Yes
- (anonymous function) → triggered by No

### Show/Hide
- ContextPtr:SetShowHideHandler(function(bHiding) if(not bHiding) then RefreshMods(); else SetListingsState("results"); end end)

### Events
- LuaEvents.OnModsBrowserNavigateBack.Add(function(args) if(not Controls.DetailsResults:IsHidden()) then SetListingsState("results"); args.Cancel = true; end end)
- LuaEvents.OnModBrowserDeleteButtonClicked.Add(function() if(g_SelectedModInfo) then local modId = g_SelectedModInfo.ModId; local version = g_SelectedModInfo.Version; local bCanUnsubscribeMod = Modding.CanUnsubscribeMod(modId, version); local bCanDeleteMod = Modding.CanDeleteMod(modId, version); if(bCan…)
- LuaEvents.RefreshMods.Add(OnRefreshMods)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## ModsBrowser (FrontEnd)
**File:** UI/FrontEnd/Modding/ModsBrowser.lua
**XML:** UI/FrontEnd/Modding/ModsBrowser.xml

### Controls
- BackButton — Button
- TitleLabel — Label
- OptionsButton — GridButton
- SmallButton1 — GridButton
- SmallButton1Label — Label
- SmallButton2 — GridButton
- SmallButton2Label — Label
- NextButton — GridButton
- InstalledPanel — LuaContext
- OptionsPopup — Box
- ShowDLCMods — CheckBox
- OptionsOK — GridButton
- ModsMenu — LuaContext

### Click Handlers
- NavigateBack() → triggered by BackButton
- (anonymous function) → triggered by SmallButton1
- (anonymous function) → triggered by SmallButton2
- (anonymous function) → triggered by NextButton
- OnOptionsButtonClick() → triggered by OptionsButton
- OnOptionsOKButtonClick() → triggered by OptionsOK

### Show/Hide
- ContextPtr:SetShowHideHandler(function(bHiding) if(not bHiding) then Controls.SmallButton2:SetHide(not Steam.IsOverlayEnabled()); end end)

### Events
- LuaEvents.ModBrowserSetDeleteButtonState.Add(function(...) SetButtonState(Controls.SmallButton1, Controls.SmallButton1Label, ...); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ModsError (FrontEnd)
**File:** UI/FrontEnd/Modding/ModsError.lua
**XML:** UI/FrontEnd/Modding/ModsError.xml

### Controls
- DeleteConfirm — Box
- ErrorText — Label
- ButtonStack — Stack
- OKButton — GridButton

### Click Handlers
- OnOK() → triggered by OKButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## ModsMenu (FrontEnd)
**File:** UI/FrontEnd/Modding/ModsMenu.lua
**XML:** UI/FrontEnd/Modding/ModsMenu.xml

### Controls
- CivBELogo — Image
- BackButton — Button
- ModsInUseLabel — Label
- NoMods — Label
- ModsScrollPanel — ScrollPanel
- Scrolly — ScrollBar
- ModsStack — Stack
- MultiPlayerButton — GridButton
- SinglePlayerButton — GridButton
- Label — Label
- ModdingSinglePlayer — LuaContext
- ModdingMultiplayer — LuaContext

### Click Handlers
- NavigateBack() → triggered by BackButton
- OnSinglePlayerClick() → triggered by SinglePlayerButton
- OnMultiPlayerClick() → triggered by MultiPlayerButton

### Show/Hide
- ContextPtr:SetShowHideHandler(function(isHiding) if (not isHiding) then UpdateDisplay(); end end)

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ModsMultiplayer (FrontEnd)
**File:** UI/FrontEnd/Modding/ModsMultiplayer.lua
**XML:** UI/FrontEnd/Modding/ModsMultiplayer.xml

### Controls
- CivBELogo — Image
- BackButton — Button
- MainStack — Stack
- InternetButton — GridButton
- LANButton — GridButton
- HotSeatButton — GridButton
- ReconnectButton — GridButton
- ModsScrollPanel — ScrollPanel
- ModsStack — Stack
- ModsInUseLabel — Label
- Label — Label
- LobbyScreen — LuaContext
- MPGameSetupScreen — LuaContext

### Click Handlers
- InternetButtonClick() → triggered by InternetButton
- LANButtonClick() → triggered by LANButton
- HotSeatButtonClick() → triggered by HotSeatButton
- ReconnectButtonClick() → triggered by ReconnectButton
- BackButtonClick() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerGameLaunched.Add(OnGameLaunched)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ModsSinglePlayer (FrontEnd)
**File:** UI/FrontEnd/Modding/ModsSinglePlayer.lua
**XML:** UI/FrontEnd/Modding/ModsSinglePlayer.xml

### Controls
- CivBELogo — Image
- BackButton — Button
- ModsInUseLabel — Label
- NoMods — Label
- ModsScrollPanel — ScrollPanel
- ModsStack — Stack
- MainStack — Stack
- PlayMapButton — GridButton
- CustomGameButton — GridButton
- LoadGameButton — GridButton
- Label — Label
- ModdingGameSetupScreen — LuaContext
- ModsCustom — LuaContext
- LoadGameScreen — LuaContext

### Click Handlers
- (anonymous function) → triggered by PlayMapButton
- (anonymous function) → triggered by CustomGameButton
- NavigateBack() → triggered by BackButton
- (anonymous function) → triggered by LoadGameButton

### Show/Hide
- ContextPtr:SetShowHideHandler(function(isHiding) if(not isHiding) then UpdateDisplay(); end end)

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ChangeSmtpPassword (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/ChangeSmtpPassword.lua
**XML:** UI/FrontEnd/Multiplayer/ChangeSmtpPassword.xml

### Controls
- Background — Box
- MainBox — Box
- BackgroundBox — Grid
- Title — Label
- Stack — Stack
- TurnNotifySmtpPassEdit — EditBox
- TurnNotifySmtpPassRetypeEdit — EditBox
- StmpPasswordMatchLabel — Label
- CancelButton — GridButton
- AcceptButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton
- OnAccept() → triggered by AcceptButton
- ValidateSmtpPassword() → triggered by TurnNotifySmtpPassEdit
- ValidateSmtpPassword() → triggered by TurnNotifySmtpPassRetypeEdit

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## DedicatedServer (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/DedicatedServer.lua
**XML:** UI/FrontEnd/Multiplayer/DedicatedServer.xml

### Controls
- MPGameSetupScreen — LuaContext

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## MPGameDefaults (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/GameSetup/MPGameDefaults.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## MPGameOptions (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/GameSetup/MPGameOptions.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- OnSenarioCheck() → triggered by ScenarioCheck
- OnMaxTurnsEditBoxChange() → triggered by MaxTurnsEdit
- OnMaxTurnsChecked() → triggered by MaxTurnsCheck
- OnTurnTimerEditBoxChange() → triggered by TurnTimerEdit
- OnTurnTimerChecked() → triggered by TurnTimerCheck
- (anonymous function) → triggered by controlTable.Button

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.My2KActivate.Add(function(activate) RefreshMapScripts(); end)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("MPGameDefaults")

---

## MPGameSetupScreen (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/GameSetup/MPGameSetupScreen.lua
**XML:** UI/FrontEnd/Multiplayer/GameSetup/MPGameSetupScreen.xml

### Controls
- MainGrid — Grid
- TitleLabel — Label
- GameNameBox — Box
- GameNameStack — Stack
- GameNameLabel — Label
- GameNameEdit — Grid
- NameBox — EditBox
- PrivateGameCheckbox — CheckBox
- BackButton — Button
- ExitButton — Button
- InnerGridBG — Grid
- OptionsScrollPanel — ScrollPanel
- Slider — ScrollBar
- GameOptionsFullStack — Stack
- DropDownOptionsStack — Stack
- MapTypePullDown — PullDown
- MapSizePullDown — PullDown
- MapTerrainPullDown — PullDown
- GameSpeedPullDown — PullDown
- TurnModeRoot — Container
- TurnModePull — PullDown
- VictoryConditionsStack — Stack
- MaxTurnStack — Stack
- MaxTurnsCheck — CheckBox
- MaxTurnsEditbox — Grid
- MaxTurnsEdit — EditBox
- TurnTimerStack — Stack
- TurnTimerCheck — CheckBox
- TurnTimerEditbox — Grid
- TurnTimerEdit — EditBox
- TurnTimerUnits — Label
- GameOptionsStack — Stack
- DLCAllowedStack — Stack
- LoadScenarioBox — Box
- ScenarioCheck — CheckBox
- ModsButton — GridButton
- ModsName — Label
- ModsHelp — Label
- LoadGameButton — GridButton
- DefaultButton — GridButton
- LaunchButton — GridButton
- LaunchButtonText — Label
- GameOptionRoot — CheckBox
- DropDownOptionRoot — Container
- OptionName — Label
- OptionDropDown — PullDown
- MPLoadGameScreen — LuaContext
- LobbyScreen — LuaContext

### Click Handlers
- OnExitGame() → triggered by ExitButton
- OnBack() → triggered by BackButton
- OnStart() → triggered by LaunchButton
- OnDefaultButton() → triggered by DefaultButton
- OnLoadGame() → triggered by LoadGameButton
- OnPrivateGame() → triggered by PrivateGameCheckbox

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("UniqueBonuses")
- include("InstanceManager")
- include("MPGameOptions")

---

## JoiningRoom (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/JoiningRoom.lua
**XML:** UI/FrontEnd/Multiplayer/JoiningRoom.xml

### Controls
- MainGrid — Grid
- JoiningLabel — Label
- CancelButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SystemUpdateUI.Add(OnSystemUpdateUI)
- Events.MultiplayerJoinRoomComplete.Add(OnJoinRoomComplete)
- Events.MultiplayerJoinRoomFailed.Add(OnJoinRoomFailed)
- Events.MultiplayerConnectionFailed.Add(OnMultiplayerConnectionFailed)
- Events.MultiplayerGameAbandoned.Add(OnMultiplayerGameAbandoned)
- Events.ConnectedToNetworkHost.Add(OnHostConnect)
- Events.MultiplayerConnectionComplete.Add(OnConnectionCompete)
- Events.MultiplayerNetRegistered.Add(OnNetRegistered)
- Events.PlayerVersionMismatchEvent.Add(OnVersionMismatch)
- Events.BeforeModsDeactivate.Add(OnBeforeModsDeactivate)
- Events.AfterModsActivate.Add(OnAfterModsActivate)
- Events.SystemUpdateUI.Add(OnUpdateUI)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## Lobby (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/Lobby.lua
**XML:** UI/FrontEnd/Multiplayer/Lobby.xml

### Controls
- MainGrid — Grid
- BackButton — Button
- InnerGridBG — Grid
- TitleLabel — Label
- SortbyServer — GridButton
- SortbyMapName — GridButton
- SortbyMapSize — GridButton
- SortbyMembers — GridButton
- SortbyDLCHosted — GridButton
- SortbyModsHosted — GridButton
- ListingScrollPanel — ScrollPanel
- ListingStack — Stack
- RefreshButton — GridButton
- RefreshButtonLabel — Label
- ListTypePulldown — PullDown
- ListTypeLabel — Label
- ConnectIPBox — Grid
- NickName — Label
- ConnectIPEdit — EditBox
- IPStatusMessage — Label
- HostButton — GridButton
- HostButtonText — Label
- Button — GridButton
- SelectHighlight — Grid
- ServerNameBox — Box
- ServerNameLabel — Label
- ServerMapTypeBox — Box
- ServerMapTypeLabel — Label
- ServerMapSizeBox — Box
- ServerMapSizeLabel — Label
- MembersLabel — Label
- DLCHostedLabel — Label
- ModsHostedLabel — Label
- JoinButton — GridButton
- MPGameSetupScreen — LuaContext

### Click Handlers
- HostButtonClick() → triggered by HostButton
- RefreshButtonClick() → triggered by RefreshButton
- BackButtonClick() → triggered by BackButton
- SelectGame() → triggered by controlTable.Button
- ServerListingButtonClick() → triggered by controlTable.JoinButton
- (anonymous function) → triggered by v.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerGameListClear.Add(OnGameListClear)
- Events.MultiplayerGameListComplete.Add(OnGameListComplete)
- Events.MultiplayerGameListUpdated.Add(OnGameListUpdated)
- Events.MultiplayerGameLaunched.Add(OnGameLaunched)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("SupportFunctions")
- include("InstanceManager")

---

## MultiplayerSelect (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/MultiplayerSelect.lua
**XML:** UI/FrontEnd/Multiplayer/MultiplayerSelect.xml

### Controls
- CivBELogo — Image
- ButtonsFadeIn — AlphaAnim
- MainStack — Stack
- StandardButton — Button
- InternetButton — Button
- LANButton — Button
- HotSeatButton — Button
- PitbossButton — Button
- ReconnectButton — Button
- BackButton — Button
- LobbyScreen — LuaContext
- MPGameSetupScreen — LuaContext

### Click Handlers
- InternetButtonClick() → triggered by InternetButton
- LANButtonClick() → triggered by LANButton
- StandardButtonClick() → triggered by StandardButton
- HotSeatButtonClick() → triggered by HotSeatButton
- PitbossButtonClick() → triggered by PitbossButton
- ReconnectButtonClick() → triggered by ReconnectButton
- BackButtonClick() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerGameLaunched.Add(OnGameLaunched)
- Events.SystemUpdateUI.Add(OnUpdateUI)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("MPGameDefaults")

---

## StagingRoom (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/StagingRoom.lua
**XML:** UI/FrontEnd/Multiplayer/StagingRoom.xml

### Controls
- MainGrid — Grid
- TitleLabel — Label
- BackButton — Button
- TabContainer — Box
- PlayersTab — GridButton
- OptionsTab — GridButton
- AllPlayerContents — Box
- Host — Grid
- ReadyHighlight — Container
- PlayerNameBox — Box
- NameInfoStack — Stack
- PlayerNameLabel — Label
- HostLabel — Label
- VoiceChatIcon — Image
- HandicapPulldown — PullDown
- HandicapLabel — Label
- CivSelectPulldown — PullDown
- ActiveTurnAnim — AlphaAnim
- CivIcon — Image
- ColonistSelectPulldown — PullDown
- ColonistIcon — Image
- SpacecraftSelectPulldown — PullDown
- SpacecraftIcon — Image
- CargoSelectPulldown — PullDown
- CargoIcon — Image
- SlotButons — Stack
- SlotTypePulldown — PullDown
- TeamPulldown — PullDown
- TeamLabel — Label
- LocalReadyCheck — CheckBox
- LocalReadyAnim — AlphaAnim
- LocalEditButton — TextButton
- RemoveButton — TextButton
- PlayerListing — Grid
- ListingScrollPanel — ScrollPanel
- SlotStack — Stack
- GameOptionsContents — Box
- OptionsScrollPanel — ScrollPanel
- GameOptionsFullStack — Stack
- DropDownOptionsStack — Stack
- MapTypePullDown — PullDown
- MapSizePullDown — PullDown
- MapTerrainPullDown — PullDown
- GameSpeedPullDown — PullDown
- TurnModeRoot — Container
- TurnModePull — PullDown
- VictoryConditionsStack — Stack
- MaxTurnStack — Stack
- MaxTurnsCheck — CheckBox
- MaxTurnsEditbox — Grid
- MaxTurnsEdit — EditBox
- TurnTimerStack — Stack
- TurnTimerCheck — CheckBox
- TurnTimerEditbox — Grid
- TurnTimerEdit — EditBox
- TurnTimerUnits — Label
- GameOptionsStack — Stack
- DLCAllowedStack — Stack
- LoadScenarioBox — Box
- ScenarioCheck — CheckBox
- ModsButton — GridButton
- ModsName — Label
- ModsHelp — Label
- GameOptionsSummary — ScrollPanel
- AdvancedOptions — Stack
- NameLabel — Label
- LoadingBox — Container
- SavedGame — Label
- HotJoinBox — Container
- MapTypeLabel — Label
- MapSizeLabel — Label
- MapTerrainLabel — Label
- GameSpeedLabel — Label
- TurnModeLabel — Label
- MaxTurns — Label
- TurnTimer — Label
- ChatPanel — Grid
- ChatScroll — ScrollPanel
- Spacer1 — Container
- ChatStack — Stack
- Spacer2 — Container
- ChatEntry — EditBox
- LuaMaxPlayerName — Label
- LowerButtonStack — Stack
- ExitButton — GridButton
- SaveButton — GridButton
- OptionsButton — GridButton
- InviteButton — GridButton
- LaunchButton — GridButton
- StrategicViewButton — Button
- StrategicMO — Image
- StrategicHL — AlphaAnim
- CountdownButton — GridButton
- HotJoinPopup — Grid
- HotJoinCancelButton — GridButton
- Text — Label
- Root — Container
- ReadyHighlight — Container
- LocalReadyCheck — Image
- LocalReadyAnim — AlphaAnim
- CivSelectPulldown — PullDown
- ActiveTurnAnim — AlphaAnim
- CivIcon — Image
- ColonistSelectPulldown — PullDown
- ColonistIcon — Image
- SpacecraftSelectPulldown — PullDown
- SpacecraftIcon — Image
- CargoSelectPulldown — PullDown
- CargoIcon — Image
- WaitOnPlayer — Image
- PlayerNameBox — Box
- NameInfoStack — Stack
- Button — Button
- PlayerNameLabel — Label
- HostLabel — Label
- VoiceChatIcon — Image
- ConnectionStatus — Image
- InvitePulldown — PullDown
- SwapButton — GridButton
- SwapButtonFlashAlpha — AlphaAnim
- SwapHighlight — Grid
- EditButton — TextButton
- HandicapPulldown — PullDown
- HandicapLabel — Label
- SlotButons — Stack
- SlotTypePulldown — PullDown
- TeamPulldown — PullDown
- TeamLabel — Label
- KickButton — Button
- LockCheck — CheckBox
- DisableBlock — Box
- EnableCheck — CheckBox
- PingTimeLabel — Label
- Box — Box
- String — Label
- GameOptionRoot — CheckBox
- DropDownOptionRoot — Container
- OptionName — Label
- OptionDropDown — PullDown
- CivTooltip — Container
- Highlight — Grid
- NameLabel — Label
- DescriptionLabel — Label
- Portrait — Image
- ChangeSmtpPassword — LuaContext
- SetCivNames — LuaContext
- ConfirmKick — LuaContext
- SaveMenu — LuaContext
- OptionsMenu_StagingRoom — LuaContext

### Click Handlers
- OnEditHost() → triggered by LocalEditButton
- OnExitGame() → triggered by ExitButton
- OnInviteButton() → triggered by InviteButton
- OnSaveButton() → triggered by SaveButton
- OnStrategicView() → triggered by StrategicViewButton
- OnCancel() → triggered by RemoveButton
- LaunchGame() → triggered by LaunchButton
- BackButtonClick() → triggered by BackButton
- BackButtonClick() → triggered by HotJoinCancelButton
- OptionsClick() → triggered by OptionsButton
- OnKickPlayer() → triggered by instance.KickButton
- OnEditPlayer() → triggered by instance.EditButton
- OnSwapPlayer() → triggered by instance.SwapButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.AIProcessingStartedForPlayer.Add(UpdateTurnStatusForPlayerID)
- Events.AIProcessingEndedForPlayer.Add(UpdateTurnStatusForPlayerID)
- Events.NewGameTurn.Add(UpdateTurnStatusForAll)
- Events.RemotePlayerTurnEnd.Add(UpdateTurnStatusForAll)
- Events.SerialEventGameInitFinished.Add(OnSerialEventGameInitFinished)
- Events.ConnectedToNetworkHost.Add(OnConnect)
- Events.MultiplayerGamePlayerUpdated.Add(OnDisconnectOrPossiblyUpdate)
- Events.MultiplayerGameHostMigration.Add(function(newHost) if(IsInLobby() and Matchmaking.IsHost()) then --PreGame.LoadPreGameSettings(); RefreshMapScripts(); RefreshDropDownOptions(); RefreshGameOptions(); UpdateGameOptionsDisplay(); SendGameOptionChanged(); OnDisconnectOrPossiblyUpdate(); end end)
- Events.MultiplayerGamePlayerDisconnected.Add(OnDisconnect)
- Events.MultiplayerGameHostMigration.Add(OnHostMigration)
- Events.MultiplayerVoiceChatStart.Add(OnMultiplayerVoiceChatStart)
- Events.MultiplayerVoiceChatEnd.Add(OnMultiplayerVoiceChatEnd)
- Events.PreGameDirty.Add(OnPreGameDirty)
- Events.MultiplayerPingTimesChanged.Add(OnPingTimesChanged)
- Events.GameMessageChat.Add(OnChat)
- Events.BeforeModsDeactivate.Add(OnBeforeModsDeactivate)
- Events.AfterModsActivate.Add(OnAfterModsActivate)
- Events.PlayerVersionMismatchEvent.Add(OnVersionMismatch)
- Events.SystemUpdateUI.Add(OnUpdateUI)
- Events.MultiplayerGameAbandoned.Add(OnAbandoned)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("SupportFunctions")
- include("TabSupport")
- include("UniqueBonuses")
- include("MPGameOptions")
- include("TurnStatusBehavior")
- include("VoiceChatLogic")

---

## VoiceChatLogic (FrontEnd)
**File:** UI/FrontEnd/Multiplayer/VoiceChatLogic.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## My2K (FrontEnd)
**File:** UI/FrontEnd/My2K.lua
**XML:** UI/FrontEnd/My2K.xml

### Controls
- My2KBG — Box
- Dialog — Grid
- WindowData — Stack
- Title — Label
- ButtonStack — Stack
- LoginButton — GridButton
- LoginText — Label
- NewUserButton — GridButton
- NewUserText — Label
- CancelButton — GridButton
- CancelText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- ContentStack — Stack
- Message — Label
- EMailTitle — Label
- Email — EditBox
- PasswordTitle — Label
- Password — EditBox
- ButtonStack — Stack
- CancelButton — GridButton
- CancelText — Label
- LoginButton — GridButton
- LoginText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- ContentStack — Stack
- Message — Label
- Email — EditBox
- Year — PullDown
- Month — PullDown
- Day — PullDown
- ButtonStack — Stack
- CancelButton — GridButton
- CancelText — Label
- NewUserButton — GridButton
- NewUserText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- ContentStack — Stack
- Message — Label
- EMailTitle — Label
- Email — EditBox
- ButtonStack — Stack
- CancelButton — GridButton
- CancelText — Label
- OkButton — GridButton
- OkText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- ContentStack — Stack
- Message — Label
- Year — PullDown
- Month — PullDown
- Day — PullDown
- ButtonStack — Stack
- CancelButton — GridButton
- CancelText — Label
- OkButton — GridButton
- OkText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- Message — Label
- TOSStack — Stack
- ContentArea — ScrollPanel
- ContentStack — Stack
- ButtonStack — Stack
- DisagreeAllButton — GridButton
- DisagreeAllText — Label
- AgreeAllButton — GridButton
- AgreeAllText — Label
- Group — Stack
- ItemName — Label
- ReadButton — GridButton
- ReadText — Label
- Dialog — Grid
- Title — Label
- ContentArea — ScrollPanel
- ContentStack — Stack
- ButtonStack — Stack
- OkButton — GridButton
- OkText — Label
- LegalText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- Message — Label
- ButtonStack — Stack
- OkButton — GridButton
- OkText — Label
- Dialog — Grid
- WindowData — Stack
- Title — Label
- Message — Label
- ButtonStack — Stack
- CancelButton — GridButton
- CancelText — Label
- OkButton — GridButton
- OkText — Label

### Click Handlers
- (anonymous function) → triggered by instance.LoginButton
- (anonymous function) → triggered by instance.NewUserButton
- m_cancelFunction() → triggered by instance.CancelButton
- m_cancelFunction() → triggered by instance.CancelButton
- (anonymous function) → triggered by instance.LoginButton
- m_cancelFunction() → triggered by instance.CancelButton
- (anonymous function) → triggered by instance.NewUserButton
- m_cancelFunction() → triggered by instance.CancelButton
- (anonymous function) → triggered by instance.OkButton
- m_cancelFunction() → triggered by instance.CancelButton
- (anonymous function) → triggered by instance.OkButton
- (anonymous function) → triggered by docInstance.ReadButton
- (anonymous function) → triggered by instance.DisagreeAllButton
- (anonymous function) → triggered by instance.AgreeAllButton
- m_cancelFunction() → triggered by instance.OkButton
- m_cancelFunction() → triggered by instance.OkButton
- m_cancelFunction() → triggered by instance.CancelButton
- (anonymous function) → triggered by instance.OkButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.CloseAnyQueuedMy2KPopup.Add(OnReturn)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## OtherMenu (FrontEnd)
**File:** UI/FrontEnd/OtherMenu.lua
**XML:** UI/FrontEnd/OtherMenu.xml

### Controls
- MainMenuScreenUI — Container
- CivBELogo — Image
- 1Slide — SlideAnim
- 1Alpha — AlphaAnim
- 2Slide — SlideAnim
- 2Alpha — AlphaAnim
- 3Slide — SlideAnim
- 3Alpha — AlphaAnim
- 4Slide — SlideAnim
- 4Alpha — AlphaAnim
- 5Slide — SlideAnim
- 5Alpha — AlphaAnim
- 6Slide — SlideAnim
- 6Alpha — AlphaAnim
- 7Slide — SlideAnim
- 7Alpha — AlphaAnim
- ButtonsFadeIn — AlphaAnim
- LatestNewsButton — Button
- CivilopediaButton — Button
- HallOfFameButton — Button
- ViewReplaysButton — Button
- CreditsButton — Button
- LeaderboardButton — Button
- BackButton — Button
- MainStack — Stack
- LatestNewsButton — GridButton
- CivilopediaButton — GridButton
- HallOfFameButton — GridButton
- ViewReplaysButton — GridButton
- CreditsButton — GridButton
- LeaderboardButton — GridButton
- BackButton — GridButton
- LatestNews — LuaContext
- Civilopedia — LuaContext
- HallOfFame — LuaContext
- Leaderboard — LuaContext
- LoadReplayMenu — LuaContext
- Credits — LuaContext

### Click Handlers
- (anonymous function) → triggered by LatestNewsButton
- (anonymous function) → triggered by CivilopediaButton
- HallOfFameClick() → triggered by HallOfFameButton
- ViewReplaysButtonClick() → triggered by ViewReplaysButton
- CreditsClicked() → triggered by CreditsButton
- LeaderboardClick() → triggered by LeaderboardButton
- BackButtonClick() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SystemUpdateUI.Add(OnSystemUpdateUI)
- LuaEvents.ReplayLoaded.Add(OnReplayLoaded)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## PreGameScreen (FrontEnd)
**File:** UI/FrontEnd/PreGameScreen.lua
**XML:** UI/FrontEnd/PreGameScreen.xml

### Controls
- Background — Image
- OutAnim — AlphaAnim
- OutImage — Image
- SubSection — Box
- SectionTitle — Label
- SubPanel — Grid
- BackButton — GridButton
- AdvancedButton — GridButton
- SponsorButton — Button
- SponsorHighlight — Image
- SponsorTypeIcon — Image
- SponsorIcon — Image
- ColonistsButton — Button
- ColonistsHighlight — Image
- ColonistsTypeIcon — Image
- ColonistsIcon — Image
- SpacecraftButton — Button
- SpacecraftHighlight — Image
- SpacecraftTypeIcon — Image
- SpacecraftIcon — Image
- CargoButton — Button
- CargoHighlight — Image
- CargoTypeIcon — Image
- CargoIcon — Image
- PlanetButton — Button
- PlanetHighlight — Image
- PlanetTypeIcon — Image
- PlanetIcon — Image
- SelectSponsor — LuaContext
- SelectColonists — LuaContext
- SelectSpacecraft — LuaContext
- SelectCargo — LuaContext
- SelectPlanet — LuaContext
- AdvancedSetup — LuaContext
- SetCivNames — LuaContext
- StartButton — GridButton

### Click Handlers
- OnBack() → triggered by BackButton
- OnStart() → triggered by StartButton
- OnAdvanced() → triggered by AdvancedButton
- OnSelectSponsor() → triggered by SponsorButton
- OnSelectColonists() → triggered by ColonistsButton
- OnSelectSpacecraft() → triggered by SpacecraftButton
- OnSelectCargo() → triggered by CargoButton
- OnSelectPlanet() → triggered by PlanetButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.SponsorSelected.Add(OnSponsorSelected)
- LuaEvents.ColonistsSelected.Add(OnColonistsSelected)
- LuaEvents.SpacecraftSelected.Add(OnSpacecraftSelected)
- LuaEvents.CargoSelected.Add(OnCargoSelected)
- LuaEvents.PlanetSelected.Add(OnPlanetSelected)
- LuaEvents.NextLoadout.Add(OnNextLoadout)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("UniqueBonuses")
- include("LoadoutUtils")
- include("SeededStartCommon")

---

## PremiumContentMenu (FrontEnd)
**File:** UI/FrontEnd/PremiumContentMenu.lua
**XML:** UI/FrontEnd/PremiumContentMenu.xml

### Controls
- TitleLabel — Label
- DLCHelpPanel — Grid
- ListingScrollPanel — ScrollPanel
- ListingStack — Stack
- Expansion1Panel — Image
- Expansion1Title — Label
- EnableExpansion1 — GridButton
- DisableExpansion1 — GridButton
- ExoPlanetsPanel — Image
- ExoPlanetsTitle — Label
- EnableExoPlanets — GridButton
- DisableExoPlanets — GridButton
- BackButton — GridButton
- AcceptButton — GridButton
- Base — Container
- PackageName — Label
- EnableDLC — Button
- DisableDLC — Button

### Click Handlers
- OnCancel() → triggered by BackButton
- OnOK() → triggered by AcceptButton
- ToggleExpansion1() → triggered by EnableExpansion1
- ToggleExpansion1() → triggered by DisableExpansion1
- ToggleExoPlanets() → triggered by EnableExoPlanets
- ToggleExoPlanets() → triggered by DisableExoPlanets
- ToggleDLC() → triggered by controlTable.EnableDLC
- ToggleDLC() → triggered by controlTable.DisableDLC

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ScenariosMenu (FrontEnd)
**File:** UI/FrontEnd/ScenariosMenu.lua
**XML:** UI/FrontEnd/ScenariosMenu.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- BackButton — GridButton
- StartButton — GridButton
- NoGames — Label
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- DetailsBackgroundImage — Image
- IconsContainer — Container
- LeftIcon — Image
- RightIcon — Image
- Title — Label
- ListingScrollPanel — ScrollPanel
- SlotStack — Stack
- MapDesc — Label
- DetailsForegroundImage — Image

### Click Handlers
- (anonymous function) → triggered by StartButton
- OnBack() → triggered by BackButton
- SetSelected() → triggered by controlTable.Button

### Show/Hide
- ContextPtr:SetShowHideHandler(function(isHide) if( not isHide ) then if (not ContextPtr:IsHotLoad()) then UIManager:SetUICursor( 1 ); Modding.ActivateAllowedDLC(); PreGame.LoadPreGameSettings(); UIManager:SetUICursor( 0 ); -- S…)

### Events
- Events.SystemUpdateUI.Add(OnSystemUpdateUI)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## SinglePlayer (FrontEnd)
**File:** UI/FrontEnd/SinglePlayer.lua
**XML:** UI/FrontEnd/SinglePlayer.xml

### Controls
- CivBELogo — Image
- MainMenuScreenUI — Container
- PlayNowSlide — SlideAnim
- PlayNowAlpha — AlphaAnim
- SeededSlide — SlideAnim
- SeededAlpha — AlphaAnim
- LoadSlide — SlideAnim
- LoadAlpha — AlphaAnim
- ScenariosSlide — SlideAnim
- ScenariosAlpha — AlphaAnim
- TutorialSlide — SlideAnim
- TutorialAlpha — AlphaAnim
- BackSlide — SlideAnim
- BackAlpha — AlphaAnim
- ButtonsFadeIn — AlphaAnim
- StartGameButton — Button
- SeededStartButton — Button
- LoadGameButton — Button
- ScenariosButton — Button
- BackButton — Button
- LoadGameScreen — LuaContext
- GameSetupScreen — LuaContext
- ScenariosScreen — LuaContext

### Click Handlers
- StartGameClick() → triggered by StartGameButton
- OnSeededStartClicked() → triggered by SeededStartButton
- OnFTUEClicked() → triggered by StartWithFTUE
- ScenariosClicked() → triggered by ScenariosButton
- LoadGameClick() → triggered by LoadGameButton
- BackButtonClick() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("LoadoutUtils")

---

## TestCivBEUIScreen (FrontEnd)
**File:** UI/FrontEnd/TestCivBEUIScreen.lua
**XML:** UI/FrontEnd/TestCivBEUIScreen.xml

### Controls
- MainMenuScreenUI — Box
- UIImageTest — Container
- CivBELogo — Image
- CivBELogo2 — Image
- CivBELogo3 — Image
- UILineTest — Container
- UIStaticLines — Container
- UIDynamicLines — Box
- test — TextButton
- agrid — GridButton
- bgrid — GridButton
- cgrid — GridButton
- SinglePlayerButton — GridButton
- EditCityName — EditBox
- BackButton — GridButton
- BackButton — Button
- TheLine — Line

### Click Handlers
- OnClose() → triggered by BackButton
- OnEditCallback() → triggered by EditCityName

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.MyLuaDebugEvent.Add(OnMyLuaDebugEvent)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## ToolTips (FrontEnd)
**File:** UI/FrontEnd/ToolTips.lua
**XML:** UI/FrontEnd/ToolTips.xml

### Controls
- ToolTipRoot — AlphaAnim
- ToolTipStore — SlideAnim
- ToolTipGrid — Grid
- ToolTipText — Label

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## Bombardment (InGame)
**File:** UI/InGame/Bombardment.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventMouseOverHex.Add(DisplayBombardArrow)
- Events.SerialEventCityInfoDirty.Add(OnCityInfoDirty)
- Events.SerialEventMouseOverHex.Add(DisplayBombardArrow)
- Events.SerialEventMouseOverHex.Add(DisplayNukeArrow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ChangePassword (InGame)
**File:** UI/InGame/ChangePassword.lua
**XML:** UI/InGame/ChangePassword.xml

### Controls
- Background — Box
- MainBox — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Title — Label
- PasswordStack — Stack
- OldPasswordStack — Stack
- OldPasswordEditBox — EditBox
- NewPasswordStack — Stack
- NewPasswordEditBox — EditBox
- RetypeNewPasswordEditBox — EditBox
- OKButton — GridButton
- CancelButton — GridButton

### Click Handlers
- OnOK() → triggered by OKButton
- OnCancel() → triggered by CancelButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## CityBannerManager (InGame)
**File:** UI/InGame/CityBannerManager.lua
**XML:** UI/InGame/CityBannerManager.xml

### Controls
- CityBanners — Container
- StrategicViewStrikeButtons — Container
- Anchor — WorldAnchor
- CityBannerShadow — Grid
- CovertOpsAnchor — WorldAnchor
- CovertOps — Container
- IntrigueHighlight — Image
- IntrigueBG — Image
- Intrigue — Image
- CovertOpsIntelReportAnchor — WorldAnchor
- IntelReport — Grid
- IntelTitle — Label
- TabRow — Box
- IntelReportTab — GridButton
- OPsHistoryTab — GridButton
- IntelReportArea — Grid
- IntelScroll — ScrollPanel
- IntelStack — Stack
- OPsHistoryArea — Grid
- HistoryScroll — ScrollPanel
- HistoryStack — Stack
- CounterIntelArea — Grid
- CounterIntelScroll — ScrollPanel
- CounterIntelStack — Stack
- BannerButton — Button
- CityBannerButtonBase — Grid
- CityBannerButtonBaseLeft — Image
- CityBannerButtonBaseRight — Image
- CityBannerBackground — Grid
- CityBannerLeftBackground — Image
- CityBannerProductionButton — Button
- CityBannerProductionImage — Image
- CityBannerRightBackground — Image
- CityPopulation — Label
- CityBannerBackgroundHL — Image
- GrowthBarShadow — TextureBar
- GrowthBar — TextureBar
- CityGrowth — Label
- ProductionBarShadow — TextureBar
- ProductionBar — TextureBar
- BuildGrowth — Label
- CityProductionName — Label
- NameStack — Stack
- CityTypeIcon — Image
- CityName — Label
- EjectGarrison — Button
- GarrisonFrame — Image
- CityBannerStrengthFrame — Image
- ShieldIcon — Image
- CityStrength — Label
- CityAttackFrame — Image
- CityAttackStack — Stack
- CityRangeStrikeContainer — Container
- CityRangeStrikeButton — Button
- AntiOrbitalStrikeContainer — Container
- AntiOrbitalStrikeButton — Button
- CityBannerHealthBarBase — Image
- CityBannerHealthBar — TextureBar
- CityMouseOverGlow — Container
- CityBannerBackgroundIcon — Image
- CityBannerBGRightHL — Image
- CityBannerBGLeftHL — Image
- CityBannerButtonGlow — AlphaAnim
- StatusBacking — Grid
- IconsStack — Stack
- RazingIcon — Label
- ResistanceIcon — Label
- ConnectedIcon — Label
- BlockadedIcon — Label
- PuppetIcon — Label
- OccupiedIcon — Label
- SpyIcon — Label
- Anchor — WorldAnchor
- CityBannerShadow — Grid
- CovertOpsAnchor — WorldAnchor
- CovertOps — Container
- IntrigueHighlight — Image
- IntrigueBG — Image
- Intrigue — Image
- CovertOpsIntelReportAnchor — WorldAnchor
- IntelReport — Grid
- IntelTitle — Label
- TabRow — Box
- IntelReportTab — GridButton
- OPsHistoryTab — GridButton
- IntelReportArea — Grid
- IntelScroll — ScrollPanel
- IntelStack — Stack
- OPsHistoryArea — Grid
- HistoryScroll — ScrollPanel
- HistoryStack — Stack
- CounterIntelArea — Grid
- CounterIntelScroll — ScrollPanel
- CounterIntelStack — Stack
- IsThisStation — Container
- BannerButton — Button
- CityBannerButtonBase — Grid
- CityBannerButtonBaseLeft — Image
- CityBannerButtonBaseRight — Image
- CityBannerBackground — Grid
- CityBannerLeftBackground — Image
- StatusIconBG — Image
- StatusIcon — Image
- CityBannerRightBackground — Image
- CityPopulation — Label
- CityBannerBackgroundHL — Image
- StatusMeterFrame — Image
- NegativeStatusMeter — TextureBar
- PositiveStatusMeter — TextureBar
- StatusMeterMarker — Image
- NameStack — Stack
- CityTypeIcon — Image
- MinorIndicator — Image
- CityName — Label
- CityBannerStrengthFrame — Image
- ShieldIcon — Image
- CityStrength — Label
- CityBannerHealthBarBase — Image
- CityBannerHealthBar — TextureBar
- CityProductionName — Label
- BuildGrowth — Label
- StatusBacking — Grid
- IconsStack — Stack
- RazingIcon — Label
- ResistanceIcon — Label
- ConnectedIcon — Label
- BlockadedIcon — Label
- PuppetIcon — Label
- OccupiedIcon — Label
- SpyIcon — Label
- Anchor — WorldAnchor
- CityRangeStrikeButton — Button
- StrengthAlpha — AlphaAnim
- MouseOver — AlphaAnim
- CityRangeStrikeAnim — AlphaAnim
- IntelReportTop — Grid
- IntelString — Label
- OpsHistoryTop — Grid
- RecordString — Label

### Click Handlers
- OnProdClick() → triggered by controls.CityBannerProductionButton
- OnBannerClick() → triggered by controlTable.BannerButton
- OnBannerClick() → triggered by controlTable.BannerButton
- OnEjectGarrisonClick() → triggered by controlTable.EjectGarrison
- OnCityRangeStrikeButtonClick() → triggered by controlTable.CityRangeStrikeButton
- OnAntiOrbitalStrikeButtonClick() → triggered by controlTable.AntiOrbitalStrikeButton
- OnOutpostBannerClick() → triggered by controlTable.BannerButton
- OnOutpostBannerClick() → triggered by controlTable.BannerButton
- OnStationBannerClick() → triggered by controlTable.BannerButton
- OnBannerClick() → triggered by controlTable.BannerButton
- OnBannerClick() → triggered by controlTable.BannerButton
- OnEjectGarrisonClick() → triggered by controlTable.EjectGarrison
- OnCityRangeStrikeButtonClick() → triggered by controlTable.CityRangeStrikeButton
- OnAntiOrbitalStrikeButtonClick() → triggered by controlTable.AntiOrbitalStrikeButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventCityCreated.Add(OnCityCreated)
- Events.SerialEventOutpostCreated.Add(OnOutpostCreated)
- Events.SerialEventStationCreated.Add(OnStationCreated)
- Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
- Events.SerialEventCityInfoDirty.Add(OnCityUpdate)
- Events.SerialEventCityInfoDirty.Add(OnOutpostUpdate)
- Events.SerialEventOutpostInfoDirty.Add(OnOutpostUpdate)
- Events.SerialEventCityInfoDirty.Add(OnStationUpdate)
- Events.CityMoved.Add(OnCityMoved)
- Events.SerialEventCityDestroyed.Add(OnCityDestroyed)
- Events.SerialEventCityCaptured.Add(OnCityDestroyed)
- Events.SerialEventOutpostRemoved.Add(OnOutpostRemoved)
- Events.SerialEventStationRemoved.Add(OnStationRemoved)
- Events.SerialEventCitySetDamage.Add(OnCitySetDamage)
- Events.SerialEventOutpostSetDamage.Add(OnOutpostSetDamage)
- Events.SerialEventSiteSetDamage.Add(OnStationSetDamage)
- Events.SpecificCityInfoDirty.Add(OnSpecificCityInfoDirty)
- Events.HexFOWStateChanged.Add(OnHexFogEvent)
- Events.InitCityRangeStrike.Add(OnInitCityRangeStrike)
- Events.UnitGarrison.Add(OnUnitGarrison)
- Events.UnitMoveQueueChanged.Add(OnUnitMoveQueueChanged)
- Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
- Events.GameplaySetActivePlayer.Add(OnCityBannerActivePlayerChanged)
- Events.RunCombatSim.Add(OnCombatBegin)
- Events.EndCombatSim.Add(OnCombatEnd)
- Events.SetCovertOpsView.Add(OnSetCovertOpsView)
- Events.CovertOpsCitySelectionChanged.Add(OnCovertOpsCitySelectionChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("SupportFunctions")
- include("IconSupport")
- include("InstanceManager")
- include("InfoTooltipInclude")
- include("CityStateStatusHelper")
- include("TabSupport")
- include("IntrigueHelper")
- include("SerializationUtilities")

---

## CityList (InGame)
**File:** UI/InGame/CityList.lua
**XML:** UI/InGame/CityList.xml

### Controls
- TechHelp — Box
- SortPopulation — Button
- SortCityName — Button
- SortStrength — Button
- SortProduction — Button
- ScrollPanel — ScrollPanel
- MainStack — Stack
- ScrollBar — ScrollBar
- UpButton — UpButton
- DownButton — DownButton
- OpenEconButton — Button
- CloseButton — TextButton
- Root — Box
- Button — Button
- CityRangeStrikeButton — Image
- CityRangeStrikeAnim — Button
- Population — Label
- GrowthBox — Box
- GrowthBarShadow — Bar
- GrowthBar — Bar
- CityGrowth — Label
- HealthBarAnchor — Box
- HealthBar — Bar
- CityName — Label
- IconCapital — Label
- Defense — Label
- ProdButton — Button
- ProdImage — Image
- ProductionBarShadow — Bar
- ProductionBar — Bar
- BuildGrowth — Label

### Click Handlers
- OpenEcon() → triggered by OpenEconButton
- OnClose() → triggered by CloseButton
- OnCityClick() → triggered by instance.Button
- OnCityRClick() → triggered by instance.Button
- OnSort() → triggered by SortPopulation
- OnSort() → triggered by SortCityName
- OnSort() → triggered by SortStrength
- OnSort() → triggered by SortProduction
- OnProdClick() → triggered by instance.ProdButton
- OnProdRClick() → triggered by instance.ProdButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventCityInfoDirty.Add(OnChangeEvent)
- Events.SerialEventCitySetDamage.Add(OnChangeEvent)
- Events.SerialEventCityDestroyed.Add(OnChangeEvent)
- Events.SerialEventCityCaptured.Add(OnChangeEvent)
- Events.SerialEventCityCreated.Add(OnChangeEvent)
- Events.SpecificCityInfoDirty.Add(OnChangeEvent)
- Events.GameplaySetActivePlayer.Add(OnChangeEvent)
- Events.OpenInfoCorner.Add(OnOpenInfoCorner)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## CityStateStatusHelper (InGame)
**File:** UI/InGame/CityStateStatusHelper.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")

---

## CityConfirmPlotPurchase (InGame)
**File:** UI/InGame/CityView/CityConfirmPlotPurchase.lua
**XML:** UI/InGame/CityView/CityConfirmPlotPurchase.xml

### Controls
- CancelButton — GridButton
- BuyButton — GridButton
- BuyLabel — Label

### Click Handlers
- OnBuyClick() → triggered by BuyButton
- OnCancelClick() → triggered by CancelButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- LuaEvents.RaiseConfirmPlotPurchase.Add(OnRaiseConfirmPlotPurchase)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## CityView (InGame)
**File:** UI/InGame/CityView/CityView.lua
**XML:** UI/InGame/CityView/CityView.xml

### Controls
- PlotButtonContainer — Container
- AllCityInfoHiddenForInit — Container
- CityBannerButtonBaseLeft — Image
- CityBannerButtonBaseLeftIn — Grid
- CityBannerButtonBase — Grid
- CityBannerButtonBaseRightIn — Grid
- CityBannerButtonBaseRight — Image
- ReturnToGameHugeBarButton — Button
- CityBannerLeftBackground — Image
- CityPopulation — Label
- GrowthBarShadow — TextureBar
- GrowthBar — TextureBar
- CityBannerBackgroundLeftIn — Grid
- TurnsUntilNewCitizen — Label
- CitizensLabel — Label
- CityBannerBackground — Grid
- PrevCityBackground — Image
- PrevCityButton — Button
- NextCityBackground — Image
- NextCityButton — Button
- CityBannerBackgroundRightIn — Grid
- ProductionTurnsLabel — Label
- ProductionItemName — Label
- CityBannerRightBackground — Image
- CityBannerProductionButton — Button
- CityBannerProductionImage — Image
- ProductionBarShadow — TextureBar
- ProductionBar — TextureBar
- HeaderLeft — Image
- HeaderCenter — Image
- HeaderRight — Image
- TradeRoutesFrame — Container
- TradeRoutesIcon — Label
- TradeRoutes — Label
- HealthFrame — Container
- HealthLabel — Label
- CityBannerStrengthFrame — Image
- ShieldIcon — Image
- Defense — Label
- HPFrame — Image
- HPMeter — TextureBar
- TitleStack — Stack
- CityCapitalIcon — Image
- CityNameTitleBarLabel — Label
- NotificationStack — Stack
- ResourceDemandedBox — Grid
- ResourceDemandedString — Label
- IconsStack — Stack
- RazingIcon — Label
- ResistanceIcon — Label
- ConnectedIcon — Label
- BlockadedIcon — Label
- PuppetIcon — Label
- OccupiedIcon — Label
- EditButton — TextButton
- CovertOps — Container
- IntrigueHighlight — Image
- IntrigueBG — Image
- Intrigue — Image
- CityCultureArea — Grid
- CultureTimeTillGrowthLabel — Label
- CultureMeter — TextureBar
- CultureMeterLineTop — Image
- CitizenManagementArea — Grid
- FocusWord — Label
- FocusLabel — Label
- ResetButton — GridButton
- CultureFocusButton — GridButton
- CultureFocusSelected — Grid
- CulturePerTurnLabel — Label
- ProductionFocusButton — GridButton
- ProductionFocusSelected — Grid
- ProdPerTurnLabel — Label
- FoodFocusButton — GridButton
- FoodFocusSelected — Grid
- FoodPerTurnLabel — Label
- EnergyFocusButton — GridButton
- EnergyFocusSelected — Grid
- EnergyPerTurnLabel — Label
- ResearchFocusButton — GridButton
- ResearchFocusSelected — Grid
- ResearchPerTurnLabel — Label
- HealthFocusButton — GridButton
- HealthFocusSelected — Grid
- HealthPerTurnLabel — Label
- UnemployedCitizens — Grid
- NumUnemployedCitizens — Label
- UnemployedCitizensLabel — Label
- ProductionArea — Grid
- ProductionButton — GridButton
- ProductionButtonLabel — Label
- PurchaseButton — GridButton
- ProductionQueue — Stack
- b1box — Grid
- b1image — Image
- b1name — Label
- b1turns — Label
- b1up — Button
- b1down — Button
- b1remove — Button
- b2box — Grid
- b2image — Image
- b2name — Label
- b2turns — Label
- b2up — Button
- b2down — Button
- b2remove — Button
- b3box — Grid
- b3image — Image
- b3name — Label
- b3turns — Label
- b3up — Button
- b3down — Button
- b3remove — Button
- b4box — Grid
- b4image — Image
- b4name — Label
- b4turns — Label
- b4up — Button
- b4down — Button
- b4remove — Button
- b5box — Grid
- b5image — Image
- b5name — Label
- b5turns — Label
- b5up — Button
- b5down — Button
- b5remove — Button
- b6box — Grid
- b6image — Image
- b6name — Label
- b6turns — Label
- b6up — Button
- b6down — Button
- b6remove — Button
- ReturnToMapButton — GridButton
- BuyPlotButton — GridButton
- BuyPlotText — Label
- RazeCityButton — GridButton
- UnrazeCityButton — GridButton
- BuildingListBackground — Grid
- ScrollPanel — ScrollPanel
- ScrollBar — ScrollBar
- BuildingStack — Stack
- ImprovementProjectsHeader — GridButton
- ImprovementProjectsHeaderLabel — Label
- ImprovementProjectsHeaderCollapse — Label
- BuildingsHeader — GridButton
- BuildingsHeaderLabel — Label
- BuildingHeaderCollapse — Label
- SpecialBuildingsHeader — GridButton
- SpecialBuildingsHeaderLabel — Label
- SpecialBuildingsHeaderCollapse — Label
- WondersHeader — GridButton
- WondersHeaderLabel — Label
- WondersHeaderCollapse — Label
- ShowQueueBuildWondersButton — CheckBox
- ShowQueueBuildWondersButton — CheckBox
- ShowQueueProductionButton — CheckBox
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- SellBuildingConfirm — Box
- SellBuildingPopupText — Label
- ButtonStack — Stack
- YesButton — GridButton
- NoButton — GridButton
- BuildingButton — Button
- BuildingImage — Image
- ContentStack — Stack
- _GuaranteeRightAlign — Container
- BuildingName — Label
- BuildingStats — Label
- SlotsStack — Stack
- NothingBox — Box
- NoneLabel — Label
- PlotButtonAnchor — WorldAnchor
- PlotBacking — Image
- PlotButtonImage — Button
- Top — Container
- Backing — Button
- Icon — Image
- BuyPlotButtonAnchor — WorldAnchor
- BuyPlotAnchoredButton — GridButton
- GridOver — Grid
- GridOut — Grid
- BuyPlotAnchoredButtonLabel — Label
- CityConfirmPlotPurchase — LuaContext

### Click Handlers
- OnEditNameClick() → triggered by EditButton
- GetPedia() → triggered by controlTable.BuildingButton
- OnRemoveSpecialist() → triggered by specialist.Backing
- OnAddSpecialist() → triggered by specialist.Backing
- GetPedia() → triggered by specialist.Backing
- OnBuildingClicked() → triggered by controlTable.BuildingButton
- GetPedia() → triggered by controlTable.BuildingButton
- (anonymous function) → triggered by ReturnToGameHugeBarButton
- OnSpecialistsHeaderSelected() → triggered by SpecialBuildingsHeader
- OnWondersHeaderSelected() → triggered by WondersHeader
- OnBuildingsHeaderSelected() → triggered by ImprovementProjectsHeader
- OnBuildingsHeaderSelected() → triggered by BuildingsHeader
- OnProductionClick() → triggered by CityBannerProductionButton
- OnResetForcedTiles() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- PlotButtonClicked() → triggered by controlTable.PlotButtonImage
- OnConfirmBuyPlotButtonClicked() → triggered by controlTable.BuyPlotAnchoredButton
- OnProductionClick() → triggered by ProductionButton
- OnRemoveClick() → triggered by b1remove
- OnRemoveClick() → triggered by b2remove
- OnRemoveClick() → triggered by b3remove
- OnRemoveClick() → triggered by b4remove
- OnRemoveClick() → triggered by b5remove
- OnRemoveClick() → triggered by b6remove
- OnSwapClick() → triggered by b1down
- OnSwapClick() → triggered by b2up
- OnSwapClick() → triggered by b2down
- OnSwapClick() → triggered by b3up
- OnSwapClick() → triggered by b3down
- OnSwapClick() → triggered by b4up
- OnSwapClick() → triggered by b4down
- OnSwapClick() → triggered by b5up
- OnSwapClick() → triggered by b5down
- OnSwapClick() → triggered by b6up
- OnSwapClick() → triggered by b6down
- OnNextCityButton() → triggered by NextCityButton
- OnPrevCityButton() → triggered by PrevCityButton
- OnReturnToMapButton() → triggered by ReturnToMapButton
- OnRazeButton() → triggered by RazeCityButton
- OnUnrazeButton() → triggered by UnrazeCityButton
- OnPurchaseButton() → triggered by PurchaseButton
- OnPortraitRClicked() → triggered by CityBannerProductionButton
- CitizenFocusChanged() → triggered by FoodFocusButton
- CitizenFocusChanged() → triggered by ProductionFocusButton
- CitizenFocusChanged() → triggered by EnergyFocusButton
- CitizenFocusChanged() → triggered by ResearchFocusButton
- CitizenFocusChanged() → triggered by CultureFocusButton
- CitizenFocusChanged() → triggered by HealthFocusButton
- OnAvoidGrowth() → triggered by AvoidGrowthButton
- (anonymous function) → triggered by ResetButton
- OnYes() → triggered by YesButton
- OnNo() → triggered by NoButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventExitCityScreen.Add(CityScreenClosed)
- Events.SpecificCityInfoDirty.Add(OnSpecificCityInfoDirty)
- Events.SerialEventCityScreenDirty.Add(OnCityViewUpdate)
- Events.SerialEventCityInfoDirty.Add(OnCityViewUpdate)
- Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)
- Events.SerialEventCityHexHighlightDirty.Add(UpdateWorkingHexes)
- Events.SerialEventMouseOverHex.Add(OnMouseOverHex)
- Events.GameplaySetActivePlayer.Add(OnEventActivePlayerChanged)
- LuaEvents.DoPlotPurchase.Add(BuyPlotAnchorButtonClicked)
- LuaEvents.ProductionPopup.Add(OnProductionPopup)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")
- include("TutorialPopupScreen")
- include("InfoTooltipInclude")
- include("IntrigueHelper")

---

## ColorKey (InGame)
**File:** UI/InGame/ColorKey.lua
**XML:** UI/InGame/ColorKey.xml

### Controls
- System_ButtonDown — Button
- System_ButtonUp — Button
- System_Label — Label
- Reload_Button — Button
- Reset_Button — Button
- Save_Button — Button

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("FLuaVector")

---

## DebugMenu (InGame)
**File:** UI/InGame/DebugMenu.lua
**XML:** UI/InGame/DebugMenu.xml

### Controls
- DebugMenu — Grid
- VersionNumber_Label — Label
- GraphicsPanel_Button — Button
- HexDebugTextPanel_Button — Button
- DebugAudio_Button — Button
- DebugTerrain_Button — Button
- ParticleEffects_Button — Button
- ColorKeyPanel_Button — Button
- DebugAdvisors_Button — Button
- TogglePauseGameplay_Button — Button
- FOW_RevealAll_Button — Button
- ResetAchievements_Button — Button
- ReloadTextures_Button — Button
- ToggleUIScratchBoxes_Button — Button
- ToggleUIScratchBoxes_Checkbox — CheckBox
- ToggleCityBanners_Button — Button
- ToggleCityBanners_Checkbox — CheckBox
- ToggleUnitFlags_Button — Button
- ToggleUnitFlags_Checkbox — CheckBox
- SyncRandSeedLabel — Label
- MapRandSeedLabel — Label
- DBMemoryAllocated — Label
- DBMemoryMaxAllocated — Label
- GCMemory — Label
- DebugAudio_Panel — Box
- AudioNextSong_Button — Button
- AudioToggleWar_Button — Button
- AudioReset_Button — Button
- AudioSoundID_Label — Label
- ParticleEffects_Panel — Box
- ParticleEffectsShowStats_Button — Button
- ParticleEffectsReloadAll_Button — Button
- ParticleEffectsStats_Panel — Box
- ParticleEffectsStats_Label0 — Label
- ParticleEffectsStats_Label1 — Label
- ParticleEffectsStats_Label2 — Label
- ParticleEffectsStats_Label3 — Label
- ParticleEffectsStats_Label4 — Label
- ParticleEffectsStats_Label5 — Label
- DebugAdvisor_Panel — Box
- NextAdvisorPrompt_Button — Button
- PrevAdvisorPrompt_Button — Button
- Graphics_Panel — LuaContext
- Terrain_Panel — LuaContext
- HexDebugText_Panel — LuaContext
- ColorKey_Panel — LuaContext

### Click Handlers
- TogglePauseGameplayClicked() → triggered by TogglePauseGameplay_Button
- RevealAll() → triggered by FOW_RevealAll_Button
- OnResetAchievementsButton() → triggered by ResetAchievements_Button
- ExploredAll() → triggered by FOW_ExploredAll_Button
- HideAll() → triggered by FOW_HideAll_Button
- ModeClicked() → triggered by ReloadTextures_Button
- ModeClicked() → triggered by DebugAudio_Button
- ModeClicked() → triggered by DebugTerrain_Button
- ModeClicked() → triggered by GraphicsPanel_Button
- ModeClicked() → triggered by HexDebugTextPanel_Button
- ModeClicked() → triggered by ColorKeyPanel_Button
- ModeClicked() → triggered by DebugAdvisors_Button
- DisplayNextTutorial() → triggered by NextAdvisorPrompt_Button
- DisplayPrevTutorial() → triggered by PrevAdvisorPrompt_Button
- ChangeAudio() → triggered by AudioNextSong_Button
- ChangeAudio() → triggered by AudioToggleWar_Button
- ChangeAudio() → triggered by AudioReset_Button
- ToggleUIScratchBoxes() → triggered by ToggleUIScratchBoxes_Checkbox
- ToggleUIScratchBoxes() → triggered by ToggleUIScratchBoxes_Button
- ToggleCityBanners() → triggered by ToggleCityBanners_Button
- ToggleUnitFlags() → triggered by ToggleUnitFlags_Button
- ModeClicked() → triggered by ParticleEffects_Button
- OnShowPEffectStats() → triggered by panel.
Controls.ParticleEffectsShowStats_Button
- OnReloadAllPEffects() → triggered by ParticleEffectsReloadAll_Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.ParticleEffectStatsResponse.Add(OnPEffectStatsResponse)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("FLuaVector")

---

## GameOver (InGame)
**File:** UI/InGame/GameOver.lua
**XML:** UI/InGame/GameOver.xml

### Controls
- BGBlock — Box
- FadeAlphaAnim — AlphaAnim
- Fader — Box
- Movie — Image
- Subtitles — Label
- AlphaAnim — AlphaAnim
- GameOverContent — Grid
- Header — Label
- Banner — Image
- Name — Label
- CivName — Label
- Text — Label
- ButtonStack — Stack
- MainMenuButton — GridButton
- KeepPlayingButton — GridButton

### Click Handlers
- (anonymous function) → triggered by MainMenuButton
- (anonymous function) → triggered by KeepPlayingButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.EndGameShow.Add(OnEndGameShow)
- LuaEvents.DebugEndGameShow.Add(OnDebugEndGameShow)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("TabSupport")
- include("CommonBehaviors")

---

## GenericWorldAnchor (InGame)
**File:** UI/InGame/GenericWorldAnchor.lua
**XML:** UI/InGame/GenericWorldAnchor.xml

### Controls
- Anchor — WorldAnchor
- Icon — Image
- SettlerRecommendationStore — Container
- Anchor — WorldAnchor
- Icon — Image
- WorkerRecommendationStore — Container
- Anchor — WorldAnchor
- Icon — Image
- ExplorerRecommendationStore — Container
- PlotButtonContainer — Container

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GenericWorldAnchor.Add(OnGenericWorldAnchor)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")

---

## GraphicsPanel (InGame)
**File:** UI/InGame/GraphicsPanel.lua
**XML:** UI/InGame/GraphicsPanel.xml

### Controls
- Exit_Button — Button
- Reload_Planet_xml — Button
- GraphicMenu — Stack
- TerrainToggle — CheckBox
- FeatureToggle — CheckBox
- CityToggle — CheckBox
- UnitToggle — CheckBox
- ForestToggle — CheckBox
- ParticleToggle — CheckBox
- FOWToggle — CheckBox
- Overlay — CheckBox
- DistanceFOG — CheckBox
- Water — CheckBox
- SSOverlay — CheckBox
- BloomToggle — CheckBox
- DoFToggle — CheckBox
- UIBlurToggle — CheckBox
- DisplayNOMIP_Button — RadioButton
- DisplayAbsMIP_Button — RadioButton
- DisplayRelMIP_Button — RadioButton
- ThreadedSubmit — CheckBox
- MultiGPU — CheckBox
- CBRebase — CheckBox
- Mode0 — CheckBox
- Mode1 — CheckBox
- Mode2 — CheckBox
- Mode3 — CheckBox
- Mode4 — CheckBox

### Click Handlers
- ModeClicked() → triggered by Exit_Button

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## HexDebugTextPanel (InGame)
**File:** UI/InGame/HexDebugTextPanel.lua
**XML:** UI/InGame/HexDebugTextPanel.xml

### Controls
- HexDebugTextMenu — Stack
- Exit_Button — Button
- HexDebug_Off_Button — RadioButton
- HexDebug_StartFertility_Button — RadioButton
- HexDebug_SettlerFert_Button — RadioButton
- HexDebug_WorkerPriority_Button — RadioButton
- HexDebug_Revealed_Button — RadioButton
- HexDebug_DangerValue_Button — RadioButton
- HexDebug_Visible_Button — RadioButton
- HexDebug_Artifact_Button — RadioButton
- HexDebug_Targeting_Button — RadioButton
- HexDebug_PlotCoords_Button — RadioButton
- HexDebug_ButtonDown — Button
- HexDebugPlayer_Label — Label
- HexDebug_ButtonUp — Button

### Click Handlers
- ModeClicked() → triggered by Exit_Button

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ImprovementSiteFlagManager (InGame)
**File:** UI/InGame/ImprovementSiteFlagManager.lua
**XML:** UI/InGame/ImprovementSiteFlagManager.xml

### Controls
- ImprovementSiteFlags — Container
- Anchor — WorldAnchor
- FlagShadow — Image
- HealthBarBG — Image
- HealthBar — Bar
- FlagBaseOutline — Image
- FlagBase — Image
- NormalSelect — Image
- HealthBarSelect — Image
- NormalButton — Button
- NormalAlphaAnim — AlphaAnim
- NormalScrollAnim — ScrollAnim
- HealthBarButton — Button
- HealthBarAlphaAnim — AlphaAnim
- HealthBarScrollAnim — ScrollAnim
- LightEffect — Image
- FlagIconAnim — AlphaAnim
- FlagIconShadow — Image
- FlagIcon — Image
- Anchor — WorldAnchor
- SettlementBannerShadow — Grid
- SettlementButton — Button
- SettlementBannerButtonBase — Grid
- SettlementBannerButtonBaseLeft — Image
- SettlementBannerBackground — Grid
- SettlementBannerLeftBackground — Image
- Population — Label
- NameStack — Stack
- Name — Label

### Click Handlers
- FlagClicked() → triggered by controlTable.NormalButton
- FlagEnter() → triggered by controlTable.NormalButton
- FlagExit() → triggered by controlTable.NormalButton
- FlagClicked() → triggered by controlTable.HealthBarButton
- FlagEnter() → triggered by controlTable.HealthBarButton
- FlagExit() → triggered by controlTable.HealthBarButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventImprovementCreated.Add(OnImprovementCreated)
- Events.HexFOWStateChanged.Add(OHexFOWStateChanged)
- Events.SerialEventImprovementDestroyed.Add(OnSerialEventImprovementDestroyed)
- Events.SerialEventUnitInfoDirty.Add(OnInfoPaneDirty)
- Events.SerialEventSiteSetDamage.Add(OnSetDamage)
- Events.CustomPlotEvent.Add(OnCustomPlotEvent)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("SupportFunctions")
- include("IconSupport")
- include("InstanceManager")

---

## InfoCorner (InGame)
**File:** UI/InGame/InfoCorner.lua
**XML:** UI/InGame/InfoCorner.xml

### Controls
- UnitList — LuaContext
- CityList — LuaContext
- ResourceList — LuaContext
- GPList — LuaContext
- TechPanel — LuaContext
- LeftPull — PullDown
- PDButton — Button
- PDImage — Image
- PDAlpha — AlphaAnim
- Button — Button
- MOImage — Image
- MOAlpha — AlphaAnim

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.OpenInfoCorner.Add(OnOpenInfoCorner)
- Events.GameplaySetActivePlayer.Add(OnInfoCornerActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## InfoTooltipInclude (InGame)
**File:** UI/InGame/InfoTooltipInclude.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.DatabaseReset.Add(ClearCache)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("StringHelperInclude")
- include("PlayerPerkHelper")

---

## InGame (InGame)
**File:** UI/InGame/InGame.lua
**XML:** UI/InGame/InGame.xml

### Controls
- CivilopediaScreen — LuaContext
- BulkUI — Container
- WorldViewControls — Container
- YieldIconManager — LuaContext
- PlotHelpManager — LuaContext
- ResourceIconManager — LuaContext
- GenericWorldAnchor — LuaContext
- CityBannerManager — LuaContext
- UnitFlagManager — LuaContext
- ImprovementSiteFlagManager — LuaContext
- SelectedUnitContainer — Container
- CovertOpsBannerContainer — Container
- CovertOpsIntelReportContainer — Container
- PopupTextContainer — Container
- WorldView — LuaContext
- CityView — LuaContext
- TechTree — LuaContext
- StagingRoom — LuaContext
- GenericPopup — LuaContext
- DeclareWarPopup — LuaContext
- TextPopup — LuaContext
- NotificationLogPopup — LuaContext
- BarbarianCampPopup — LuaContext
- StationGreetingPopup — LuaContext
- TechAwardPopup — LuaContext
- WonderPopup — LuaContext
- EconomicOverview — LuaContext
- MilitaryOverview — LuaContext
- GameOver — LuaContext
- ChooseFreeItem — LuaContext
- QuestPopup — LuaContext
- QuestCompletePopup — LuaContext
- SetUnitName — LuaContext
- SetCityName — LuaContext
- ProductionPopup — LuaContext
- ChooseInternationalTradeRoute — LuaContext
- ChooseTradeRouteNewHome — LuaContext
- TradeRouteOverview — LuaContext
- ChooseGoodyHutRewardPopup — LuaContext
- ChooseAffinityPopup — LuaContext
- PlotBonusPopup — LuaContext
- AffinityLevelUpPopup — LuaContext
- TopPanel — LuaContext
- AlertContainer — Container
- AlertStack — Stack
- PlayerChange — LuaContext
- ContentSwitch — LuaContext
- QuestLogPopup — LuaContext
- UnitUpgradePopup — LuaContext
- CovertOpsPopup — LuaContext
- VirtuesPopup — LuaContext
- DiploPopup — LuaContext
- AdvisorInfoPopup — LuaContext
- AdvisorModal — LuaContext
- Advisors — LuaContext
- TutorialPopup — LuaContext
- ScreenEdgeScrolling — Container
- ScrollTop — Button
- ScrollBottom — Button
- ScrollLeft — Button
- ScrollRight — Button
- GameMenu — LuaContext
- RetireConfirmPopup — LuaContext
- DebugMenu — LuaContext
- NetworkDebug — LuaContext
- FiraxisLiveMessaging — LuaContext
- DebugStats — Container
- FPSText — Label
- VisInfo — Label
- DrawCalls — Label
- SerialEventStream — Label
- NonSerialEventStream — Label
- LocalMachineEventStream — Label
- TimerRate — Label
- AlertTop — Container
- AlertMessageLabel — Label
- Anchor — WorldAnchor
- SlideAnim — SlideAnim
- AlphaAnimIn — AlphaAnim
- AlphaAnimOut — AlphaAnim
- Text — Label

### Click Handlers
- ScrollMouseEnter() → triggered by ScrollTop
- ScrollMouseExit() → triggered by ScrollTop
- ScrollMouseEnter() → triggered by ScrollBottom
- ScrollMouseExit() → triggered by ScrollBottom
- ScrollMouseEnter() → triggered by ScrollLeft
- ScrollMouseExit() → triggered by ScrollLeft
- ScrollMouseEnter() → triggered by ScrollRight
- ScrollMouseExit() → triggered by ScrollRight

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventShowInGameMenu.Add(ShowInGameMenu)
- Events.GameOptionsChanged.Add(OnGameOptionsChanged)
- Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)
- Events.SerialEventExitCityScreen.Add(OnExitCityScreen)
- Events.SerialEventToggleTechWeb.Add(OnTechTreeToggled)
- Events.GameplayAlertMessage.Add(OnGameplayAlertMessage)
- Events.SerialEventGameDataDirty.Add(RefreshOrbitalView)
- Events.SerialEventHexGridOn.Add(RefreshOrbitalView)
- Events.SerialEventHexGridOff.Add(RefreshOrbitalView)
- Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
- Events.SerialEventSetOrbitalView.Add(OnSetOrbitalView)
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)
- Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- Events.UnitSelectionChanged.Add(OnUnitSelectionChange)
- Events.SerialEventMouseOverHex.Add(OnMouseOverHex)
- Events.UnitSelectionCleared.Add(OnUnitSelectionCleared)
- Events.SerialEventUnitDestroyed.Add(OnUnitDestroyed)
- Events.AddPopupTextEvent.Add(AddPopupText)
- Events.UnitHexHighlight.Add(OnUnitHexHighlight)
- Events.ChangeGameState.Add(OnChangeGameState)
- Events.SystemUpdateUI.Add(SystemUpdateUIHandler)
- Events.GameViewTypeChanged.Add(OnGameViewTypeChanged)
- LuaEvents.OnRecommendationCheckChanged.Add(SetRecommendationCheck)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("FLuaVector")
- include("GameplayUtilities")
- include("InstanceManager")
- include("Bombardment")
- include("Planetfall")
- include("VoiceChatLogic")

---

## IntrigueHelper (InGame)
**File:** UI/InGame/IntrigueHelper.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## DiploTrade (InGame)
**File:** UI/InGame/LeaderHead/DiploTrade.lua
**XML:** UI/InGame/LeaderHead/DiploTrade.xml

### Controls
- Button — GridButton
- Name — Label
- ButtonSize — Box
- CivIconFrame — Container
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Button — GridButton
- CityName — Label
- CityPop — Label
- Button — GridButton
- CityName — Label
- CityPop — Label
- Button — GridButton
- Button — GridButton
- ProposalLabel — Label
- VoteLabel — Label
- Container — Container
- Button — GridButton
- AmountEdit — EditBox
- DurationEdit — Label
- Container — Container
- Button — GridButton
- ProposalLabel — Label
- VoteLabel — Label
- DurationEdit — Label
- LeaderSpeechFrame — Grid
- NameText — Label
- MoodText — Label
- LeaderNameItems — Label
- PlayerNameItems — Label
- UsPanel — Box
- UsPocketPanel — ScrollPanel
- UsPocketLeaderStack — Stack
- UsPocketLeaderClose — GridButton
- UsPocketCitiesStack — Stack
- UsPocketCitiesClose — GridButton
- UsPocketStack — Stack
- UsPocketFavors — GridButton
- UsPocketEnergy — GridButton
- UsPocketEnergyPerTurn — GridButton
- UsPocketResearchPerTurn — GridButton
- UsPocketStrategic — GridButton
- UsPocketStrategicStack — Stack
- UsPocketOpenBorders — GridButton
- UsPocketAlliance — GridButton
- UsPocketTradeAgreement — GridButton
- UsPocketCoopAgreement — GridButton
- UsPocketCities — GridButton
- UsPocketOtherPlayer — GridButton
- UsPocketOtherPlayerStack — Stack
- UsPocketOtherPlayerPeace — GridButton
- UsPocketOtherPlayerWar — GridButton
- ThemPanel — Box
- ThemPocketPanel — ScrollPanel
- ThemPocketLeaderStack — Stack
- ThemPocketLeaderClose — GridButton
- ThemPocketCitiesStack — Stack
- ThemPocketCitiesClose — GridButton
- ThemPocketStack — Stack
- ThemPocketFavors — GridButton
- ThemPocketEnergy — GridButton
- ThemPocketEnergyPerTurn — GridButton
- ThemPocketResearchPerTurn — GridButton
- ThemPocketStrategic — GridButton
- ThemPocketStrategicStack — Stack
- ThemPocketOpenBorders — GridButton
- ThemPocketAlliance — GridButton
- ThemPocketTradeAgreement — GridButton
- ThemPocketCoopAgreement — GridButton
- ThemPocketCities — GridButton
- ThemPocketOtherPlayer — GridButton
- ThemPocketOtherPlayerStack — Stack
- ThemPocketOtherPlayerPeace — GridButton
- ThemPocketOtherPlayerWar — GridButton
- YourOffer — Label
- TheirOffer — Label
- UsTablePanel — ScrollPanel
- UsTableStack — Stack
- UsTablePeaceTreaty — GridButton
- UsTableFavors — GridButton
- UsFavorsFrame — Grid
- UsFavorsAmount — EditBox
- UsTableGold — GridButton
- UsGoldFrame — Grid
- UsGoldAmount — EditBox
- UsTableGoldPerTurn — Container
- UsTableGoldPerTurnButton — GridButton
- UsGoldPerTurnFrame — Grid
- UsGoldPerTurnAmount — EditBox
- UsGoldPerTurnTurns — Label
- UsTableResearchPerTurn — Container
- UsTableResearchPerTurnButton — GridButton
- UsResearchPerTurnFrame — Grid
- UsResearchPerTurnAmount — EditBox
- UsResearchPerTurnTurns — Label
- UsTableStrategicStack — Stack
- UsTableOpenBorders — GridButton
- UsTableOpenBordersDuration — Label
- UsTableAlliance — GridButton
- UsTableTradeAgreement — GridButton
- UsTableCoopAgreement — GridButton
- UsTableCitiesStack — Stack
- UsTableDeclareWarStack — Stack
- UsDeclareWarDuration — Label
- UsTableMakePeaceStack — Stack
- UsMakePeaceDuration — Label
- UsTableCover — Box
- ThemTablePanel — ScrollPanel
- ThemTableStack — Stack
- ThemTablePeaceTreaty — GridButton
- ThemTableFavors — GridButton
- ThemFavorsFrame — Grid
- ThemFavorsAmount — EditBox
- ThemTableGold — GridButton
- ThemGoldFrame — Grid
- ThemGoldAmount — EditBox
- ThemTableGoldPerTurn — Container
- ThemTableGoldPerTurnButton — GridButton
- ThemGoldPerTurnFrame — Grid
- ThemGoldPerTurnAmount — EditBox
- ThemGoldPerTurnTurns — Label
- ThemTableResearchPerTurn — Container
- ThemTableResearchPerTurnButton — GridButton
- ThemTableResearchPerTurnFrame — Grid
- ThemResearchPerTurnAmount — EditBox
- ThemResearchPerTurnTurns — Label
- ThemTableStrategicStack — Stack
- ThemTableOpenBorders — GridButton
- ThemTableOpenBordersDuration — Label
- ThemTableAlliance — GridButton
- ThemTableTradeAgreement — GridButton
- ThemTableCoopAgreement — GridButton
- ThemTableCitiesStack — Stack
- ThemTableDeclareWarStack — Stack
- ThemDeclareWarDuration — Label
- ThemTableMakePeaceStack — Stack
- ThemMakePeaceDuration — Label
- ThemTableCover — Box
- WhatDoYouWantButton — GridButton
- WhatWillYouGiveMeButton — GridButton
- WhatWillMakeThisWorkButton — GridButton
- WhatWillEndThisWarButton — GridButton
- WhatConcessionsButton — GridButton
- CancelButton — GridButton
- ProposeButton — GridButton
- ThemCivIconFrame — Box
- ThemCivIconBG — Image
- ThemCivIcon — Image
- ThemCivIconHighlight — Image
- DiscussionText — Label

### Click Handlers
- OnEqualizeDeal() → triggered by WhatWillMakeThisWorkButton
- OnEqualizeDeal() → triggered by WhatWillEndThisWarButton
- OnEqualizeDeal() → triggered by WhatConcessionsButton
- OnWhatDoesAIWant() → triggered by WhatDoYouWantButton
- OnWhatWillAIGive() → triggered by WhatWillYouGiveMeButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.AILeaderMessage.Add(LeaderMessageHandler)
- Events.LeavingLeaderViewMode.Add(OnLeavingLeader)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("TradeLogic")

---

## DiscussionDialog (InGame)
**File:** UI/InGame/LeaderHead/DiscussionDialog.lua
**XML:** UI/InGame/LeaderHead/DiscussionDialog.xml

### Controls
- RootOptions — Box
- LeaderSpeechFrame — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- TitleText — Label
- MoodText — Label
- LeaderSpeech — Label
- TalkOptionsFrame — Box
- TalkOptionStack — Stack
- Button1 — GridButton
- Button1Label — Label
- Button2 — GridButton
- Button2Label — Label
- Button3 — GridButton
- Button3Label — Label
- Button4 — GridButton
- Button4Label — Label
- Button5 — GridButton
- Button5Label — Label
- Button6 — GridButton
- Button6Label — Label
- Button7 — GridButton
- Button7Label — Label
- Button8 — GridButton
- Button8Label — Label
- BackButton — GridButton
- LeaderPanel — Grid
- CloseLeaderPanelButton — Button
- LeaderScrollPanel — ScrollPanel
- ScrollBar — ScrollBar
- LeaderStack — Stack
- DenounceConfirm — Box
- DenounceButtonStack — Stack
- DenounceConfirmYes — GridButton
- DenounceConfirmNo — GridButton
- WarConfirm — Box
- WarButtonStack — Stack
- WarConfirmYes — GridButton
- WarConfirmNo — GridButton
- Button — GridButton
- LeaderButtonLabel — Label

### Click Handlers
- OnBack() → triggered by BackButton
- OnButton1() → triggered by Button1
- OnButton2() → triggered by Button2
- OnButton3() → triggered by Button3
- OnButton4() → triggered by Button4
- OnButton5() → triggered by Button5
- OnButton6() → triggered by Button6
- OnButton7() → triggered by Button7
- OnButton8() → triggered by Button8
- OnLeaderSelect() → triggered by instanceControls.Button
- OnCloseLeaderPanelButton() → triggered by CloseLeaderPanelButton
- OnDenonceConfirmYes() → triggered by DenounceConfirmYes
- OnDenounceConfirmNo() → triggered by DenounceConfirmNo
- OnWarConfirmYes() → triggered by WarConfirmYes
- OnWarConfirmNo() → triggered by WarConfirmNo

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.AILeaderMessage.Add(LeaderMessageHandler)
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.LeavingLeaderViewMode.Add(OnLeavingLeader)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("GameplayUtilities")
- include("InfoTooltipInclude")

---

## LeaderHeadRoot (InGame)
**File:** UI/InGame/LeaderHead/LeaderHeadRoot.lua
**XML:** UI/InGame/LeaderHead/LeaderHeadRoot.xml

### Controls
- GamestateTransitionAnimIn — SlideAnim
- GamestateTransitionAnimOut — SlideAnim
- AnimBarTop — SlideAnim
- AnimAlphaTop — AlphaAnim
- BlackBarTop — Box
- AnimBarBottom — SlideAnim
- AnimAlphaBottom — AlphaAnim
- BlackBarBottom — Box
- RootOptions — Box
- LeaderSpeechFrame — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- TitleText — Label
- MoodText — Label
- LeaderSpeech — Label
- TalkOptionStack — Stack
- WarButton — GridButton
- TradeButton — GridButton
- DemandButton — GridButton
- DiscussButton — GridButton
- BackButton — GridButton
- DiscussionDialog — LuaContext
- DiploTrade — LuaContext

### Click Handlers
- OnClose() → triggered by BackButton
- OnDiscuss() → triggered by DiscussButton
- OnTrade() → triggered by TradeButton
- OnDemand() → triggered by DemandButton
- OnWarOrPeace() → triggered by WarButton

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.AILeaderMessage.Add(LeaderMessageHandler)
- Events.LeavingLeaderViewMode.Add(OnLeavingLeader)
- Events.WarStateChanged.Add(WarStateChangedHandler)
- LuaEvents.LeaderheadPopupClosed.Add(OnLeaderheadPopupClosed)
- LuaEvents.LeaderheadRootShow.Add(OnLeaderheadShow)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("GameplayUtilities")
- include("InfoTooltipInclude")

---

## LoadoutRoot (InGame)
**File:** UI/InGame/Loadout/LoadoutRoot.lua
**XML:** UI/InGame/Loadout/LoadoutRoot.xml

### Controls
- FoundReligionHeading — Label
- LoadOutSubheader — Label
- LoadoutSlotsPanel — Box
- LoadoutSlotStack — Stack
- ColonistsButton — GridButton
- LoadoutColonistsName — Label
- LoadoutColonistsDescription — Label
- SpacecraftButton — GridButton
- LoadoutSpacecraftName — Label
- LoadoutSpacecraftDescription — Label
- CargoButton — GridButton
- LoadoutCargoName — Label
- LoadoutCargoDescription — Label
- CargoPanel — Box
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- LaunchButton — GridButton
- SelectionHighlight — AlphaAnim
- AutoButton — GridButton
- Button — GridButton
- Name — Label
- Description — Label

### Click Handlers
- OnColonistsClick() → triggered by ColonistsButton
- OnSpacecraftClick() → triggered by SpacecraftButton
- OnCargoClick() → triggered by CargoButton
- (anonymous function) → triggered by itemInstance.Button
- OnLaunchButtonClicked() → triggered by LaunchButton
- OnAutoButtonClicked() → triggered by AutoButton

### Show/Hide
- ShowHide(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## GameMenu (InGame)
**File:** UI/InGame/Menus/GameMenu.lua
**XML:** UI/InGame/Menus/GameMenu.xml

### Controls
- Text — Label
- Text — Label
- Root — Stack
- TextLabel — Label
- Text — Label
- Text — Label
- BGBlock — Box
- MainContainer — Container
- MainStack — Stack
- RestartGameButton — GridButton
- RetireButton — GridButton
- QuickSaveButton — GridButton
- SaveGameButton — GridButton
- LoadGameButton — GridButton
- OptionsButton — GridButton
- StarshipsButton — GridButton
- MainMenuButton — GridButton
- ExitGameButton — GridButton
- ReturnButton — GridButton
- DetailsButton — TextButton
- ModsButton — TextButton
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- TypeLabel — Label
- SizeLabel — Label
- DifficultyName — Label
- DifficultyLabel — Label
- SpeedName — Label
- SpeedLabel — Label
- DetailsPanel — Grid
- ScrollPanel — ScrollPanel
- OptionsStack — Stack
- DetailsLeader — Label
- DetailsCiv — Label
- SetupOptions — Stack
- GameOptions — Stack
- VictoryConditions — Stack
- AdvancedOptions — Stack
- ModsPanel — Box
- ModsScrollPanel — ScrollPanel
- ModsStack — Stack
- ExitConfirm — Box
- Message — Label
- Yes — GridButton
- No — GridButton
- TouchHelpButton — Button
- LoadMenu — LuaContext
- SaveMenu — LuaContext
- SaveMapMenu — LuaContext
- OptionsMenu_InGame — LuaContext
- TouchControlsMenu — LuaContext

### Click Handlers
- OnQuickSave() → triggered by QuickSaveButton
- OnSave() → triggered by SaveGameButton
- OnLoad() → triggered by LoadGameButton
- OnOptions() → triggered by OptionsButton
- OnStarshipsButtonPressed() → triggered by StarshipsButton
- OnExitGame() → triggered by ExitGameButton
- OnMainMenu() → triggered by MainMenuButton
- OnRestartGame() → triggered by RestartGameButton
- OnRetire() → triggered by RetireButton
- OnReturn() → triggered by ReturnButton
- OnGameDetails() → triggered by DetailsButton
- OnGameMods() → triggered by ModsButton
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- (anonymous function) → triggered by Yes
- (anonymous function) → triggered by No
- OnTouchHelpButton() → triggered by TouchHelpButton

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.GameplaySetActivePlayer.Add(OnGameMenuActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")
- include("MapUtilities")

---

## SaveMapMenu (InGame)
**File:** UI/InGame/Menus/SaveMapMenu.lua
**XML:** UI/InGame/Menus/SaveMapMenu.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- ButtonText — Label
- Delete — GridButton
- BackButton — GridButton
- SaveButton — GridButton
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- LargeMapImage — Image
- MapSaveDesc — Label
- TimeSaved — Label
- NameBox — EditBox
- MapType — Image
- MapSize — Image
- DeleteConfirm — Box
- Message — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnSave() → triggered by SaveButton
- OnEditBoxChange() → triggered by NameBox
- OnDelete() → triggered by Delete
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- OnBack() → triggered by BackButton
- SetSelected() → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("SupportFunctions")

---

## SaveMenu (InGame)
**File:** UI/InGame/Menus/SaveMenu.lua
**XML:** UI/InGame/Menus/SaveMenu.xml

### Controls
- InstanceRoot — Container
- Button — GridButton
- SelectHighlight — Grid
- ButtonText — Label
- BGBlock — Box
- CloseButton — Button
- Delete — GridButton
- DeleteLabel — Label
- BackButton — GridButton
- SaveButton — GridButton
- SaveButtonLabel — Label
- CloudCheck — CheckBox
- ScrollPanel — ScrollPanel
- LoadFileButtonStack — Stack
- ArrowButton — Button
- GameInfo — Stack
- NameBoxFrame — Grid
- NameBox — EditBox
- LeaderName — Label
- SponsorName — Label
- CivIcon — Image
- TypeLabel — Label
- SizeLabel — Label
- DifficultyName — Label
- DifficultyLabel — Label
- SpeedName — Label
- SpeedLabel — Label
- OverwriteFile — Grid
- SavedCivIcon — Image
- SavedLeaderName — Label
- SavedSponsorName — Label
- SavedInfoStack — Stack
- Title — Label
- TimeSaved — Label
- CurrentTurn — Label
- GameType — Label
- DeleteConfirm — Box
- Message — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnSave() → triggered by SaveButton
- OnSave() → triggered by ArrowButton
- OnEditBoxChange() → triggered by NameBox
- OnDelete() → triggered by Delete
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- OnBack() → triggered by BackButton
- OnBack() → triggered by CloseButton
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Button
- OnSaveMap() → triggered by SaveMapButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("SupportFunctions")
- include("UniqueBonuses")
- include("MapUtilities")

---

## NetworkDebug (InGame)
**File:** UI/InGame/NetworkDebug.lua
**XML:** UI/InGame/NetworkDebug.xml

### Controls
- NetworkDebugMenu — Stack
- Exit_Button — Button
- VerboseLoggingToggle — CheckBox
- MaxMessages — Label
- DecreaseMessageCount — Button
- IncreaseMessageCount — Button

### Click Handlers
- VerboseLoggingToggleClicked() → triggered by VerboseLoggingToggle
- ExitClicked() → triggered by Exit_Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## NewTurn (InGame)
**File:** UI/InGame/NewTurn.lua
**XML:** UI/InGame/NewTurn.xml

### Controls
- Anim — AlphaAnim
- NewTurnGrid — Grid
- NewTurn — Label
- NewTurnInfo — Label
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.ActivePlayerTurnStart.Add(OnTurnStart)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("GameplayUtilities")

---

## Planetfall (InGame)
**File:** UI/InGame/Planetfall.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## PlayerChange (InGame)
**File:** UI/InGame/PlayerChange.lua
**XML:** UI/InGame/PlayerChange.xml

### Controls
- Background — Box
- MainContainer — Container
- SaveStack — Stack
- MainBox — Grid
- Icon — Image
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- NextPlayer — Label
- Title — Label
- OverallBox — Stack
- Stack — Stack
- EnterPassword — Label
- EnterPasswordOutline — Grid
- EnterPasswordEditBox — EditBox
- MiddleBox — Stack
- ContinueButton — GridButton
- ChangePasswordButton — GridButton
- ChangePasswordLabel — Label
- BottomBox — Stack
- SaveButton — GridButton
- MainMenuButton — GridButton
- ExitConfirm — Box
- Message — Label
- Yes — GridButton
- No — GridButton
- ChangePassword — LuaContext
- SaveMenu — LuaContext

### Click Handlers
- OnContinue() → triggered by ContinueButton
- OnChangePassword() → triggered by ChangePasswordButton
- OnSave() → triggered by SaveButton
- OnMainMenu() → triggered by MainMenuButton
- OnYes() → triggered by Yes
- OnNo() → triggered by No

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.GameplaySetActivePlayer.Add(OnPlayerChangedEvent)
- LuaEvents.PasswordChanged.Add(function(ePlayer) OnPasswordChanged( ePlayer ); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## PlayerPerkHelper (InGame)
**File:** UI/InGame/PlayerPerkHelper.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.DatabaseReset.Add(ClearCache)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## PlotHelpManager (InGame)
**File:** UI/InGame/PlotHelpManager.lua
**XML:** UI/InGame/PlotHelpManager.xml

### Controls
- TheBox — Button
- Grid — Grid
- Text — Label

### Click Handlers
- (anonymous function) → triggered by TheBox
- (anonymous function) → triggered by TheBox

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventMouseOverHex.Add(DoUpdateXY)
- Events.CameraViewChanged.Add(OnCameraViewChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("PlotMouseoverInclude")
- include("ResourceTooltipGenerator")

---

## PlotMouseoverInclude (InGame)
**File:** UI/InGame/PlotMouseoverInclude.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("SupportFunctions")

---

## AdvisorInfoPopup (InGame)
**File:** UI/InGame/Popups/AdvisorInfoPopup.lua
**XML:** UI/InGame/Popups/AdvisorInfoPopup.xml

### Controls
- Button — Button
- PlayerTitleLabel — Label
- TitleLabel — Label
- Forward — Button
- Back — Button
- DescriptionPanel — ScrollPanel
- Spacer1 — Container
- DescriptionLabel — Label
- Spacer2 — Container
- RelatedConceptPanel — ScrollPanel
- RelatedConceptButtonStack — Stack
- EconomicAdvisor — Box
- EconomicAdvisorPortrait1 — Image
- EconomicAdvisorPortrait2 — Image
- EconomicAdvisorPortrait3 — Image
- EconomicAdvisorLabel — Label
- ForeignAdvisor — Box
- ForeignAdvisorPortrait1 — Image
- ForeignAdvisorPortrait2 — Image
- ForeignAdvisorPortrait3 — Image
- ForeignAdvisorLabel — Label
- MilitaryAdvisor — Box
- MilitaryAdvisorPortrait1 — Image
- MilitaryAdvisorPortrait2 — Image
- MilitaryAdvisorPortrait3 — Image
- MilitaryAdvisorLabel — Label
- ScienceAdvisor — Box
- ScienceAdvisorPortrait1 — Image
- ScienceAdvisorPortrait2 — Image
- ScienceAdvisorPortrait3 — Image
- ScienceAdvisorLabel — Label
- AdvisorLabel — Label
- Civilopedia — GridButton
- Civilopedia_List — GridButton
- CloseButton — Button

### Click Handlers
- ConceptSelected() → triggered by controlTable.Button
- OnCloseButtonClicked() → triggered by CloseButton
- OnCivilopediaClicked() → triggered by Civilopedia
- OnCivilopediaListClicked() → triggered by Civilopedia_List
- OnForwardClicked() → triggered by Forward
- OnBackClicked() → triggered by Back

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(Close)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## AdvisorModal (InGame)
**File:** UI/InGame/Popups/AdvisorModal.lua
**XML:** UI/InGame/Popups/AdvisorModal.xml

### Controls
- PlayerTitleLabel — Label
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- TitleLabel — Label
- DescriptionLabel — Label
- EconomicAdvisor — Image
- ForeignAdvisor — Image
- MilitaryAdvisor — Image
- ScienceAdvisor — Image
- AdvisorLabel — Label
- ConfirmButton — GridButton
- CancelButton — GridButton
- DontShowAgainCheckbox — CheckBox

### Click Handlers
- OnConfirmButtonClicked() → triggered by ConfirmButton
- OnCancelButtonClicked() → triggered by CancelButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(Close)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## AffinityLevelUpPopup (InGame)
**File:** UI/InGame/Popups/AffinityLevelUpPopup.lua
**XML:** UI/InGame/Popups/AffinityLevelUpPopup.xml

### Controls
- BGBlock — Box
- AlphaAnim — AlphaAnim
- OuterGrid — Grid
- TitleLabel — Label
- Banner — Image
- AffinityImage — Image
- ContentStack — Stack
- FlavorLabel — Label
- DetailsLabel — Label
- CloseButton — GridButton

### Click Handlers
- ClosePopup() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InfoTooltipInclude")

---

## BarbarianCampPopup (InGame)
**File:** UI/InGame/Popups/BarbarianCampPopup.lua
**XML:** UI/InGame/Popups/BarbarianCampPopup.xml

### Controls
- TitleLabel — Label
- DescriptionLabel — Label
- CloseButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## ChooseAffinityPopup (InGame)
**File:** UI/InGame/Popups/ChooseAffinityPopup.lua
**XML:** UI/InGame/Popups/ChooseAffinityPopup.xml

### Controls
- Button — Button
- SelectionAnim — AlphaAnim
- Name — Label
- Help — Label
- TitleLabel — Label
- DescriptionLabel — Label
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- ConfirmButton — GridButton

### Click Handlers
- (anonymous function) → triggered by controlTable.Button
- (anonymous function) → triggered by ConfirmButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")

---

## ChooseFreeItem (InGame)
**File:** UI/InGame/Popups/ChooseFreeItem.lua
**XML:** UI/InGame/Popups/ChooseFreeItem.xml

### Controls
- Button — Button
- SelectionAnim — AlphaAnim
- Icon64 — Image
- Name — Label
- Help — Label
- TitleLabel — Label
- DescriptionLabel — Label
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- CloseButton — GridButton
- ConfirmButton — GridButton

### Click Handlers
- (anonymous function) → triggered by ConfirmButton
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")

---

## ChooseGoodyHutReward (InGame)
**File:** UI/InGame/Popups/ChooseGoodyHutReward.lua
**XML:** UI/InGame/Popups/ChooseGoodyHutReward.xml

### Controls
- Button — Button
- SelectionAnim — AlphaAnim
- Name — Label
- Help — Label
- TitleLabel — Label
- DescriptionLabel — Label
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- ConfirmButton — GridButton

### Click Handlers
- (anonymous function) → triggered by controlTable.Button
- (anonymous function) → triggered by ConfirmButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")

---

## ChooseInternationalTradeRoutePopup (InGame)
**File:** UI/InGame/Popups/ChooseInternationalTradeRoutePopup.lua
**XML:** UI/InGame/Popups/ChooseInternationalTradeRoutePopup.xml

### Controls
- ChooseInternationalTradeRoutePopup — Context
- Button — GridButton
- CivIcon — Image
- GoToCity — Button
- DetailsStack — Stack
- RouteName — Label
- Bonuses — Label
- BottomPanel — Grid
- CloseButton — Button
- TradeUnitIcon — Image
- StartingCity — Label
- UnitInfo — Label
- AutoRenewCheckBox — CheckBox
- SortByPullDown — PullDown
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- PreviousRouteLabel — Box
- PreviousRouteStack — Stack
- YourCitiesHeader — GridButton
- YourCitiesHeaderLabel — Label
- YourCitiesStack — Stack
- YourOutpostsHeader — GridButton
- YourOutpostsHeaderLabel — Label
- YourOutpostsStack — Stack
- OtherCivsHeader — GridButton
- OtherCivsHeaderLabel — Label
- OtherCivsStack — Stack
- StationsHeader — GridButton
- StationsHeaderLabel — Label
- StationsStack — Stack
- TradeOverviewButton — GridButton
- ChooseConfirm — Box
- ConfirmText — Label
- ButtonStack — Stack
- ConfirmYes — GridButton
- ConfirmNo — GridButton

### Click Handlers
- TradeOverview() → triggered by TradeOverviewButton
- OnClose() → triggered by CloseButton
- (anonymous function) → triggered by controlTable.Button
- (anonymous function) → triggered by itemInstance.Button
- (anonymous function) → triggered by itemInstance.GoToCity
- (anonymous function) → triggered by itemInstance.Button
- (anonymous function) → triggered by itemInstance.Button
- OnConfirmYes() → triggered by ConfirmYes
- OnConfirmNo() → triggered by ConfirmNo

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopupMessage)
- Events.UnitSelectionChanged.Add(OnDirty)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("CommonBehaviors")
- include("TradeRouteHelpers")

---

## ChoosePantheonPopup (InGame)
**File:** UI/InGame/Popups/ChoosePantheonPopup.lua
**XML:** UI/InGame/Popups/ChoosePantheonPopup.xml

### Controls
- Button — Button
- BounceAnim — AlphaAnim
- BounceGrid — Grid
- Box — Box
- Name — Label
- Description — Label
- BottomPanel — Grid
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- CloseButton — GridButton
- PanelTitle — Label
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image
- ChooseConfirm — Box
- ConfirmText — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnClose() → triggered by CloseButton
- (anonymous function) → triggered by itemInstance.Button
- OnYes() → triggered by Yes
- OnNo() → triggered by No

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopupMessage)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- Events.UnitSelectionChanged.Add(OnDirty)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## ChooseTradeUnitNewHome (InGame)
**File:** UI/InGame/Popups/ChooseTradeUnitNewHome.lua
**XML:** UI/InGame/Popups/ChooseTradeUnitNewHome.xml

### Controls
- ChooseTradeUnitNewHomePopup — Context
- Button — GridButton
- CivIcon — Image
- GoToCity — Button
- CityName — Label
- CityDescription — Label
- BottomPanel — Grid
- CloseButton — Button
- TradeUnitIcon — Image
- StartingCity — Label
- UnitInfo — Label
- UnitRange — Label
- ItemScrollPanel — ScrollPanel
- ItemStack — Stack
- TradeOverviewButton — GridButton
- ChooseConfirm — Box
- ConfirmText — Label
- ButtonStack — Stack
- ConfirmYes — GridButton
- ConfirmNo — GridButton

### Click Handlers
- TradeOverview() → triggered by TradeOverviewButton
- OnClose() → triggered by CloseButton
- (anonymous function) → triggered by itemInstance.GoToCity
- (anonymous function) → triggered by itemInstance.Button
- OnConfirmYes() → triggered by ConfirmYes
- OnConfirmNo() → triggered by ConfirmNo

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopupMessage)
- Events.UnitSelectionChanged.Add(OnDirty)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## CityStateDiploPopup (InGame)
**File:** UI/InGame/Popups/CityStateDiploPopup.lua
**XML:** UI/InGame/Popups/CityStateDiploPopup.xml

### Controls
- BGBlock — Box
- Popup — Grid
- TitleIcon — Image
- TitleLabel — Label
- CivIcon — Image
- DescriptionLabel — Label
- BackgroundImage — Image
- StatusIconBG — Image
- StatusIcon — Image
- NegativeStatusMeter — TextureBar
- PositiveStatusMeter — TextureBar
- StatusLabel — Label
- StatusInfo — Label
- StatusMeterMarker — Image
- QuestLabel — Label
- QuestInfo — TextButton
- AllyLabel — Label
- AllyIconContainer — Container
- AllyIconBG — Image
- AllyIconShadow — Image
- AllyIcon — Image
- AllyText — Label
- TraitLabel — Label
- TraitInfo — Label
- PersonalityLabel — Label
- PersonalityInfo — Label
- ResourcesLabel — Label
- ResourcesInfo — Label
- ButtonScrollPanel — ScrollPanel
- ButtonStack — Stack
- PeaceButton — Button
- PeaceLabel — Label
- PeaceAnim — AlphaAnim
- PeaceButtonHL — Grid
- GiveButton — Button
- GiveLabel — Label
- GiveAnim — AlphaAnim
- GiveButtonHL — Grid
- PledgeButton — Button
- PledgeLabel — Label
- PledgeAnim — AlphaAnim
- PledgeButtonHL — Grid
- RevokePledgeButton — Button
- RevokePledgeLabel — Label
- RevokePledgeAnim — AlphaAnim
- RevokePledgeButtonHL — Grid
- TakeButton — Button
- TakeLabel — Label
- TakeAnim — AlphaAnim
- TakeButtonHL — Grid
- WarButton — Button
- WarLabel — Label
- WarAnim — AlphaAnim
- WarButtonHL — Grid
- NoUnitSpawningButton — Button
- NoUnitSpawningLabel — Label
- NoUnitSpawningAnim — AlphaAnim
- NoUnitSpawningButtonHL — Grid
- BuyoutButton — Button
- BuyoutLabel — Label
- BuyoutAnim — AlphaAnim
- BuyoutButtonHL — Grid
- GiveStack — Stack
- SmallGiftButton — Button
- SmallGift — Label
- SmallGiftAnim — AlphaAnim
- SmallGiftButtonHL — Grid
- MediumGiftButton — Button
- MediumGift — Label
- MediumGiftAnim — AlphaAnim
- MediumGiftButtonHL — Grid
- LargeGiftButton — Button
- LargeGift — Label
- LargeGiftAnim — AlphaAnim
- LargeGiftButtonHL — Grid
- UnitGiftButton — Button
- UnitGift — Label
- UnitGiftAnim — AlphaAnim
- UnitGiftButtonHL — Grid
- TileImprovementGiftButton — Button
- TileImprovementGift — Label
- TileImprovementGiftAnim — AlphaAnim
- TileImprovementGiftButtonHL — Grid
- ExitGiveButton — Button
- TakeStack — Stack
- GoldTributeButton — Button
- GoldTributeLabel — Label
- GoldTributeAnim — AlphaAnim
- GoldTributeButtonHL — Grid
- UnitTributeButton — Button
- UnitTributeLabel — Label
- UnitTributeAnim — AlphaAnim
- UnitTributeButtonHL — Grid
- ExitTakeButton — Button
- CloseButton — GridButton
- FindOnMapButton — GridButton
- BullyConfirm — Box
- BullyConfirmLabel — Label
- YesBully — GridButton
- NoBully — GridButton

### Click Handlers
- OnQuestInfoClicked() → triggered by QuestInfo
- OnPledgeButtonClicked() → triggered by PledgeButton
- OnRevokePledgeButtonClicked() → triggered by RevokePledgeButton
- OnWarButtonClicked() → triggered by WarButton
- OnPeaceButtonClicked() → triggered by PeaceButton
- OnStopStartSpawning() → triggered by NoUnitSpawningButton
- OnGiveButtonClicked() → triggered by GiveButton
- OnTakeButtonClicked() → triggered by TakeButton
- OnCloseButtonClicked() → triggered by CloseButton
- OnFindOnMapButtonClicked() → triggered by FindOnMapButton
- OnGiftUnit() → triggered by UnitGiftButton
- OnSmallGold() → triggered by SmallGiftButton
- OnMediumGold() → triggered by MediumGiftButton
- OnBigGold() → triggered by LargeGiftButton
- OnGiftUnit() → triggered by UnitGiftButton
- OnGiftTileImprovement() → triggered by TileImprovementGiftButton
- OnCloseGive() → triggered by ExitGiveButton
- OnGoldTributeButtonClicked() → triggered by GoldTributeButton
- OnUnitTributeButtonClicked() → triggered by UnitTributeButton
- OnCloseTake() → triggered by ExitTakeButton
- OnYesBully() → triggered by YesBully
- OnNoBully() → triggered by NoBully

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnEventReceived)
- Events.SerialEventGameDataDirty.Add(OnGameDataDirty)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")
- include("CityStateStatusHelper")

---

## CityStateGreetingPopup (InGame)
**File:** UI/InGame/Popups/CityStateGreetingPopup.lua
**XML:** UI/InGame/Popups/CityStateGreetingPopup.xml

### Controls
- TitleIcon — Image
- TitleLabel — Label
- CivIcon — Image
- DescriptionLabel — Label
- BackgroundImage — Image
- CityStateMeterThingy — Box
- StatusIconBG — Image
- StatusIcon — Image
- NegativeStatusMeter — TextureBar
- PositiveStatusMeter — TextureBar
- StatusLabel — Label
- StatusInfo — Label
- StatusMeterMarker — Image
- QuestLabel — Label
- QuestInfo — Label
- AllyLabel — Label
- AllyIconContainer — Container
- AllyIconBG — Image
- AllyIconShadow — Image
- AllyIcon — Image
- AllyText — Label
- TraitLabel — Label
- TraitInfo — Label
- PersonalityLabel — Label
- PersonalityInfo — Label
- ResourcesLabel — Label
- ResourcesInfo — Label
- ScreenButton — Button
- CloseButton — GridButton
- FindOnMapButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton
- OnCloseButtonClicked() → triggered by ScreenButton
- OnFindOnMapButtonClicked() → triggered by FindOnMapButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")
- include("CityStateStatusHelper")

---

## ConfirmKick (InGame)
**File:** UI/InGame/Popups/ConfirmKick.lua
**XML:** UI/InGame/Popups/ConfirmKick.xml

### Controls
- Background — Box
- MainBox — Box
- Title — Label
- KickDialog — Label
- CancelButton — GridButton
- AcceptButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton
- OnAccept() → triggered by AcceptButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.SetKickPlayer.Add(function(playerID, playerName) g_kickIdx = playerID; g_kickName = playerName; UpdateKickLabel(); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## CovertOpsPanel (InGame)
**File:** UI/InGame/Popups/CovertOpsPanel.lua
**XML:** UI/InGame/Popups/CovertOpsPanel.xml

### Controls
- ParentSize — Box
- MainScrollPanel — ScrollPanel
- OuterStack — Stack
- HQStack — Stack
- MissionStack — Stack
- CounterintelStack — Stack
- CityStack — Stack
- ProjectStack — Stack
- MainScrollBar — ScrollBar
- PlayerChoice — Grid
- Cancel — GridButton
- Assign — GridButton
- Header — Grid
- Project — GridButton
- Selected — Grid
- ProjectNameLabel — Label
- ProjectEffectLabel — Label
- Header — Grid
- ContentStack — Stack
- ProjectNameLabel — Label
- UnavailableContent — Container
- NoneSelectedContent — Container
- SelectProjectButton — GridButton
- StartingProjectContent — Container
- SwitchProjectFromStartingButton — GridButton
- ProgressBar — Grid
- BarEmpty — Image
- BarNext — Image
- BarCurrent — Image
- Turns — Label
- ActiveContent — Container
- EffectLabel — Label
- SwitchProjectFromActiveButton — Button
- Header — Grid
- Header — Grid
- Header — Grid
- Header — Grid
- Header — Grid
- None — Grid
- Spy — Grid
- Selected — Grid
- Name — Label
- LevelValue — Image
- Assign — GridButton
- Turns — Box
- Spy — GridButton
- Selected — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Name — Label
- LevelValue — Image
- CityName — Label
- Assign — GridButton
- Action — Label
- ProgressBar — Grid
- BarEmpty — Image
- BarNext — Image
- BarCurrent — Image
- Turns — Label
- OperationIcon — Image
- OperationList — PullDown
- OpGrid — GridData
- Operation — GridButton
- Icon — Image
- Action — Label
- Difficulty — Label
- IntrigueBG — Image
- Intrigue — Image
- ReqIntrigue — Image
- ReqIntrigueLabel — Label
- TurnsValue — Label
- AddedArea — Label
- Spy — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Name — Label
- Action — Label
- CityName — Label
- Assign — GridButton
- ProgressBar — Grid
- BarEmpty — Image
- BarNext — Image
- BarCurrent — Image
- Turns — Label
- City — GridButton
- Selected — Grid
- CivIconFrame — Container
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Name — Label
- IntrigueBG — Image
- Intrigue — Image

### Click Handlers
- (anonymous function) → triggered by instance.Project
- OnSelectProject() → triggered by instance.SelectProjectButton
- OnSelectProject() → triggered by instance.SwitchProjectFromStartingButton
- OnSelectProject() → triggered by instance.SwitchProjectFromActiveButton
- OnSelectProject() → triggered by instance.SwitchProjectFromStartingButton
- OnReturnToHQ() → triggered by ui.Assign
- (anonymous function) → triggered by ui.City
- OnPrepareAgentForAssignedCity() → triggered by ui.Assign
- (anonymous function) → triggered by ui.Spy
- OnAbortTravel() → triggered by ui.Assign
- (anonymous function) → triggered by ui.Spy
- OnPrepareAgentForAssignedCity() → triggered by ui.Assign
- (anonymous function) → triggered by operation.
					uiOperation.Operation
- (anonymous function) → triggered by ui.Spy
- OnAbortOperation() → triggered by ui.Assign
- OnPrepareAgentForAssignedCity() → triggered by ui.Assign
- (anonymous function) → triggered by ui.Spy
- (anonymous function) → triggered by ui.Spy
- OnAbortTravel() → triggered by ui.Assign
- OnPrepareAgentForAssignedCity() → triggered by ui.Assign
- (anonymous function) → triggered by ui.Spy
- callbackAssign() → triggered by Assign
- callbackCancel() → triggered by Cancel

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.AIProcessingStartedForPlayer.Add(OnAITurnStart)
- Events.ActivePlayerTurnStart.Add(OnPlayerTurnStart)
- Events.RemotePlayerTurnStart.Add(OnPlayerTurnStart)
- Events.SerialEventEspionageScreenDirty.Add(OnSerialEventEspionageScreenDirty)
- LuaEvents.CovertOpsCloseAnyOpenPulldowns.Add(OnCovertOpsCloseAnyOpenPulldowns)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")
- include("UIExtras")
- include("GameplayUtilities")

---

## CovertOpsPopup (InGame)
**File:** UI/InGame/Popups/CovertOpsPopup.lua
**XML:** UI/InGame/Popups/CovertOpsPopup.xml

### Controls
- OuterGrid — Grid
- CloseButton — Button
- InnerGridBG — Grid
- CovertOpsPanel — LuaContext

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.SearchForPediaEntry.Add(OnCivilopediaSearch)
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## DeclareWarPopup (InGame)
**File:** UI/InGame/Popups/DeclareWarPopup.lua
**XML:** UI/InGame/Popups/DeclareWarPopup.xml

### Controls
- Base — Box
- IconFrame — Image
- IconBG — Image
- IconShadow — Image
- Icon — Image
- Label — Label
- Base — Box
- IconFrame — Image
- IconBG — Image
- IconShadow — Image
- Icon — Image
- IconHighlight — Image
- Label — Label
- Base — Box
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image
- CityName — Label
- Bonuses — Label
- TopBarSlideAnim — SlideAnim
- BlackBarTop — Box
- BottomBarSlideAnim — SlideAnim
- BlackBarBottom — Box
- AlphaAnim — AlphaAnim
- ButtonStackFrame — Grid
- ButtonStack — Stack
- PopupText — Label
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- CivRivalIconFrame — Box
- CivRivalIconBG — Image
- CivRivalIcon — Image
- CivRivalIconHighlight — Image
- DeclareWarDetailsScrollPanel — ScrollPanel
- DeclareWarDetailsStack — Stack
- UnderProtectionOfHeader — Button
- UnderProtectionOfStack — Stack
- UnderProtectionOfNone — Box
- AlliedCityStatesHeader — Button
- AlliedCityStatesStack — Stack
- AlliedCityStatesNone — Box
- ActiveDealsHeader — Button
- ActiveDealsStack — Stack
- ActiveDealsNone — Label
- DealsFromThemHeader — Label
- DealsFromThem — Label
- DealsSeparator — Grid
- DealsFromYouHeader — Label
- DealsFromYou — Label
- DealsSpacer — Box
- TradeRoutesHeader — Button
- TradeRoutesStack — Stack
- TradeRoutesNone — Box
- Button2 — GridButton
- Button2Text — Label
- Button1 — GridButton
- Button1Text — Label

### Click Handlers
- clickHandlerPreventClose() → triggered by button
- clickHandler() → triggered by button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnDisplay)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("CommonBehaviors")

---

## Demographics (InGame)
**File:** UI/InGame/Popups/Demographics.lua
**XML:** UI/InGame/Popups/Demographics.xml

### Controls
- BGBlock — Box
- InGameSet — Grid
- BackButton — GridButton
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- Title — Label
- BigStack — Stack
- MainStack — Stack
- Name — Label
- Rank — Label
- ValueTT — Box
- Value — Label
- BestTT — Box
- BestIconBG — Image
- BestIconShadow — Image
- BestIcon — Image
- Best — Label
- AverageTT — Box
- Average — Label
- WorstTT — Box
- WorstIconBG — Image
- WorstIconShadow — Image
- WorstIcon — Image
- Worst — Label

### Click Handlers
- OnBack() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnBack)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")

---

## DiploCurrentDeals (InGame)
**File:** UI/InGame/Popups/DiploCurrentDeals.lua
**XML:** UI/InGame/Popups/DiploCurrentDeals.xml

### Controls
- DealsPanel — Container
- ListScrollPanel — ScrollPanel
- LeftScrollBar — ScrollBar
- AllDealsStack — Stack
- NoDealsText — Grid
- CurrentDealsButton — GridButton
- CurrentDealsLabel — Label
- CurrentDealsStack — Stack
- HistoricDealsButton — GridButton
- HistoricDealsLabel — Label
- HistoricDealsStack — Stack
- RightSide — Box
- UsPocketStack — Stack
- ThemPocketStack — Stack
- UsPocketLeaderStack — Stack
- ThemPocketLeaderStack — Stack
- UsPocketCitiesStack — Stack
- ThemPocketCitiesStack — Stack
- UsPocketStrategicStack — Stack
- ThemPocketStrategicStack — Stack
- UsPocketVoteStack — Stack
- ThemPocketVoteStack — Stack
- UsPocketPanel — ScrollPanel
- ThemPocketPanel — ScrollPanel
- UsPocketThirdPartyPeace — GridButton
- ThemPocketThirdPartyPeace — GridButton
- UsPocketThirdPartyWar — GridButton
- ThemPocketThirdPartyWar — GridButton
- UsPocketCities — GridButton
- ThemPocketCities — GridButton
- UsPocketStrategic — GridButton
- ThemPocketStrategic — GridButton
- UsPocketVote — GridButton
- ThemPocketVote — GridButton
- UsPocketThirdParty — GridButton
- ThemPocketThirdParty — GridButton
- UsPocketFavors — GridButton
- ThemPocketFavors — GridButton
- UsPocketEnergy — GridButton
- ThemPocketEnergy — GridButton
- UsPocketEnergyPerTurn — GridButton
- UsPocketResearchPerTurn — GridButton
- ThemPocketEnergyPerTurn — GridButton
- ThemPocketResearchPerTurn — GridButton
- UsPocketOpenBorders — GridButton
- ThemPocketOpenBorders — GridButton
- UsPocketTradeAgreement — GridButton
- ThemPocketTradeAgreement — GridButton
- UsPocketAlliance — GridButton
- ThemPocketAlliance — GridButton
- UsPocketResearchAgreement — GridButton
- ThemPocketResearchAgreement — GridButton
- UsPocketLeaderClose — Button
- UsPocketCitiesClose — Button
- UsPocketOtherPlayer — Button
- UsPocketOtherPlayerPeace — Button
- UsPocketOtherPlayerWar — Button
- UsPocketOtherPlayerStack — Stack
- ThemPocketLeaderClose — Button
- ThemPocketCitiesClose — Button
- ThemPocketOtherPlayer — Button
- ThemPocketOtherPlayerPeace — Button
- ThemPocketOtherPlayerWar — Button
- ThemPocketOtherPlayerStack — Stack
- CancelButton — Button
- ProposeButton — Button
- UsTablePanel — ScrollPanel
- UsTableStack — Stack
- UsTablePeaceTreaty — GridButton
- UsTableFavors — GridButton
- UsFavorsFrame — Grid
- UsFavorsAmount — EditBox
- UsTableGold — GridButton
- UsGoldFrame — Grid
- UsGoldAmount — EditBox
- UsTableGoldPerTurn — Container
- UsTableGoldPerTurnButton — GridButton
- UsGoldPerTurnFrame — Grid
- UsGoldPerTurnAmount — EditBox
- UsGoldPerTurnTurns — Label
- UsTableResearchPerTurn — Container
- UsTableResearchPerTurnButton — GridButton
- UsResearchPerTurnFrame — Grid
- UsResearchPerTurnAmount — EditBox
- UsResearchPerTurnTurns — Label
- UsTableStrategicStack — Stack
- UsTableOpenBorders — GridButton
- UsTableOpenBordersDuration — Label
- UsTableAlliance — GridButton
- UsTableTradeAgreement — GridButton
- UsTableCoopAgreement — GridButton
- UsTableCitiesStack — Stack
- UsTableDeclareWarStack — Stack
- UsDeclareWarDuration — Label
- UsTableMakePeaceStack — Stack
- UsMakePeaceDuration — Label
- ThemTablePanel — ScrollPanel
- ThemTableStack — Stack
- ThemTablePeaceTreaty — GridButton
- ThemTableFavors — GridButton
- ThemFavorsFrame — Grid
- ThemFavorsAmount — EditBox
- ThemTableGold — GridButton
- ThemGoldFrame — Grid
- ThemGoldAmount — EditBox
- ThemTableGoldPerTurn — Container
- ThemTableGoldPerTurnButton — GridButton
- ThemGoldPerTurnFrame — Grid
- ThemGoldPerTurnAmount — EditBox
- ThemGoldPerTurnTurns — Label
- ThemTableResearchPerTurn — Container
- ThemTableResearchPerTurnButton — GridButton
- ThemTableResearchPerTurnFrame — Grid
- ThemResearchPerTurnAmount — EditBox
- ThemResearchPerTurnTurns — Label
- ThemTableStrategicStack — Stack
- ThemTableOpenBorders — GridButton
- ThemTableOpenBordersDuration — Label
- ThemTableAlliance — GridButton
- ThemTableTradeAgreement — GridButton
- ThemTableCoopAgreement — GridButton
- ThemTableCitiesStack — Stack
- ThemTableDeclareWarStack — Stack
- ThemDeclareWarDuration — Label
- ThemTableMakePeaceStack — Stack
- ThemMakePeaceDuration — Label
- TradeDetails — Container
- TurnStart — Label
- TurnEnd — Label
- U — Grid
- UsCivIconFrame — Box
- UsCivIconBG — Image
- UsCivIcon — Image
- UsCivIconHighlight — Image
- UsText — Label
- ThemCivIconFrame — Box
- ThemCivIconBG — Image
- ThemCivIcon — Image
- ThemCivIconHighlight — Image
- ThemText — Label
- DealButton — GridButton
- Highlight — Grid
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- PlayerLabel — Label
- CivLabel — Label
- TurnsLabel — Label
- Button — Button
- CityName — Label
- CityPop — Label
- Button — Button
- Button — Button
- ProposalLabel — Label
- VoteLabel — Label
- Button — GridButton
- Name — Label
- ButtonSize — Box
- CivSymbol — Image
- Button — GridButton
- CityName — Label
- CityPop — Label
- Container — Container
- Button — GridButton
- AmountEdit — EditBox
- DurationEdit — Label
- Container — Container
- Button — Button
- ProposalLabel — Label
- VoteLabel — Label
- DurationEdit — Label

### Click Handlers
- (anonymous function) → triggered by controlTable.DealButton
- (anonymous function) → triggered by controlTable.DealButton
- ToggleStack() → triggered by HistoricDealsButton
- ToggleStack() → triggered by CurrentDealsButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("TradeLogic")

---

## DiploPopup (InGame)
**File:** UI/InGame/Popups/DiploPopup.lua
**XML:** UI/InGame/Popups/DiploPopup.xml

### Controls
- OuterGrid — Box
- CloseButton — Button
- TabRow — Box
- RelationshipsTab — GridButton
- DealHistoryTab — GridButton
- InnerGridBG — Grid
- RelationshipsPanel — LuaContext
- DealHistoryPanel — LuaContext

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("TabSupport")

---

## DiploRelationships (InGame)
**File:** UI/InGame/Popups/DiploRelationships.lua
**XML:** UI/InGame/Popups/DiploRelationships.xml

### Controls
- GlobalPoliticsHeader — GridButton
- MainScrollPanel — ScrollPanel
- MajorStack — Stack
- LeaderButton — Button
- LeaderStack — Stack
- NameBox — GridButton
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- LeaderName — Label
- CivName — Label
- DiploState — Label
- FavorsState — Label
- TeamID — Label
- ScoreBox — GridButton
- Score — Label
- AffinitiesBox — GridButton
- AffinitiesStack — Stack
- PoliticsBox — GridButton
- PoliticsStack — Stack
- Favors — Label
- WondersTitle — Label
- StatusBox — GridButton
- StatusStack — Stack
- Box — Box
- Label — Label
- Box — Box
- Label — Label
- Box — Container
- Label — Label
- WarConfirm — Grid
- Message — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnYes() → triggered by Yes
- OnNo() → triggered by No
- OnWarButton() → triggered by controlTable.WarButton
- LeaderSelected() → triggered by controlTable.LeaderButton
- LeaderSelected() → triggered by controlTable.NameBox
- LeaderSelected() → triggered by controlTable.ScoreBox
- LeaderSelected() → triggered by controlTable.AffinitiesBox
- LeaderSelected() → triggered by controlTable.PoliticsBox
- LeaderSelected() → triggered by controlTable.StatusBox

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventScoreDirty.Add(UpdateDisplay)
- Events.SerialEventCityInfoDirty.Add(UpdateDisplay)
- Events.SerialEventGameDataDirty.Add(UpdateDisplay)
- Events.MultiplayerGamePlayerDisconnected.Add(UpdateDisplay)
- Events.GameplaySetActivePlayer.Add(OnDiploListActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")
- include("InfoTooltipInclude")
- include("CityStateStatusHelper")
- include("UIExtras")

---

## DiploVotePopup (InGame)
**File:** UI/InGame/Popups/DiploVotePopup.lua
**XML:** UI/InGame/Popups/DiploVotePopup.xml

### Controls
- Button — GridButton
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image
- ButtonText — Label
- InfoLabel — Label
- ScrollPanel — ScrollPanel
- ButtonStack — Stack
- CloseButton — TextButton

### Click Handlers
- DoDiploVoteChosen() → triggered by controlTable.Button
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopupMessage)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")

---

## EconomicGeneralInfo (InGame)
**File:** UI/InGame/Popups/EconomicGeneralInfo.lua
**XML:** UI/InGame/Popups/EconomicGeneralInfo.xml

### Controls
- SortPopulation — GridButton
- SortCityName — GridButton
- SortStrength — GridButton
- SortFood — GridButton
- SortResearch — GridButton
- SortGold — GridButton
- SortCulture — GridButton
- SortProduction — GridButton
- GoldScroll — ScrollPanel
- GoldStack — Stack
- TotalGold — Box
- TotalGoldValue — Label
- NetGold — Box
- NetGoldValue — Label
- ScienceLost — Box
- ScienceLostValue — Label
- GrossGold — Box
- GrossGoldValue — Label
- TotalExpense — Box
- TotalExpenseValue — Label
- CityToggle — Button
- CityIncomeValue — Label
- CityStack — Stack
- CityIncome — Box
- CityIncomeValue — Label
- DiploIncome — Box
- DiploIncomeValue — Label
- ReligionIncome — Box
- ReligionIncomeValue — Label
- TradeToggle — Button
- TradeIncomeValue — Label
- TradeStack — Stack
- UnitExpense — Box
- UnitExpenseValue — Label
- BuildingsToggle — Button
- BuildingExpenseValue — Label
- BuildingsStack — Stack
- BuildingExpense — Box
- BuildingExpenseValue — Label
- TileExpense — Box
- TileExpenseValue — Label
- RouteExpense — Box
- RouteExpenseValue — Label
- DiploExpense — Box
- DiploExpenseValue — Label
- BeaconExpense — Box
- BeaconExpenseValue — Label
- MainScroll — ScrollPanel
- ScrollBar — ScrollBar
- MainStack — Stack
- TradeIncome — Box
- CityName — Label
- TradeIncomeValue — Label
- Root — Box
- GrowthBox — Image
- GrowthBarShadow — Image
- GrowthBar — Image
- CityGrowth — Label
- Population — Label
- HealthBarBox — Image
- GreenBar — Image
- YellowBar — Image
- RedBar — Image
- CityName — Label
- IconCapital — Label
- Defense — Label
- Food — Label
- ScienceBox — Grid
- Science — Label
- Energy — Label
- Culture — Label
- Production — Label
- ProdButton — GridButton
- ProdImage — Image
- ProdBox — Image
- ProductionBarShadow — Image
- ProductionBar — Image
- BuildGrowth — Label

### Click Handlers
- OnCityToggle() → triggered by CityToggle
- OnTradeToggle() → triggered by TradeToggle
- OnBuildingsToggle() → triggered by BuildingsToggle
- OnSort() → triggered by SortPopulation
- OnSort() → triggered by SortCityName
- OnSort() → triggered by SortStrength
- OnSort() → triggered by SortProduction
- OnSort() → triggered by SortFood
- OnSort() → triggered by SortGold
- OnSort() → triggered by SortCulture
- OnSort() → triggered by SortResearch
- OnSort() → triggered by SortFaith
- OnProdClick() → triggered by instance.ProdButton
- OnProdRClick() → triggered by instance.ProdButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## EconomicOverview (InGame)
**File:** UI/InGame/Popups/EconomicOverview.lua
**XML:** UI/InGame/Popups/EconomicOverview.xml

### Controls
- CloseButton — Button
- Title — Label
- TabContainer — Grid
- GeneralInfoButton — GridButton
- HealthButton — GridButton
- EconomicGeneralInfo — LuaContext
- HealthInfo — LuaContext

### Click Handlers
- OnClose() → triggered by CloseButton
- OnGeneralInfoButton() → triggered by GeneralInfoButton
- OnHealthButton() → triggered by HealthButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)
- LuaEvents.LeaveEconomyOverview.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("TabSupport")
- include("IconSupport")

---

## EmptyPopup (InGame)
**File:** UI/InGame/Popups/EmptyPopup.lua
**XML:** UI/InGame/Popups/EmptyPopup.xml

### Controls
- _(no `id`, `Id`, or `ID` attributes found in XML)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## EndGameMenu (InGame)
**File:** UI/InGame/Popups/EndGameMenu.lua
**XML:** UI/InGame/Popups/EndGameMenu.xml

### Controls
- BGBlock — Box
- BGWin — Grid
- BackgroundImageClip — ScrollPanel
- BackgroundImage — Image
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image
- VictoryText — Label
- TabRow — Box
- GameOverTab — GridButton
- RankingTab — GridButton
- GameOverReasonContainer — Grid
- EndGameReason — Label
- GameOverContainer — Grid
- EndGameText — Label
- MainMenuButton — GridButton
- BackButton — GridButton
- Ranking — LuaContext
- EndGameReplay — LuaContext

### Click Handlers
- OnMainMenu() → triggered by MainMenuButton
- OnBack() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.EndGameShow.Add(OnDisplay)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("TabSupport")
- include("CommonBehaviors")

---

## EndGameReplay (InGame)
**File:** UI/InGame/Popups/EndGameReplay.lua
**XML:** UI/InGame/Popups/EndGameReplay.xml

### Controls
- MessageText — Label
- ReplayMessageScrollPanel — ScrollPanel
- ReplayMessageStack — Stack

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## GenericPopup (InGame)
**File:** UI/InGame/Popups/GenericPopup.lua
**XML:** UI/InGame/Popups/GenericPopup.xml

### Controls
- ButtonStackFrame — Grid
- ButtonStack — Stack
- PopupText — Label
- Button1 — GridButton
- Button1Text — Label
- Button2 — GridButton
- Button2Text — Label
- Button3 — GridButton
- Button3Text — Label
- Button4 — GridButton
- Button4Text — Label
- CloseButton — GridButton
- EmptyPopup — LuaContext

### Click Handlers
- clickHandlerPreventClose() → triggered by button
- clickHandler() → triggered by button
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventGameMessagePopup.Add(OnDisplay)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## GoldenAgePopup (InGame)
**File:** UI/InGame/Popups/GoldenAgePopup.lua
**XML:** UI/InGame/Popups/GoldenAgePopup.xml

### Controls
- TitleLabel — Label
- DescriptionLabel — Label
- CloseButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## GoodyHutPopup (InGame)
**File:** UI/InGame/Popups/GoodyHutPopup.lua
**XML:** UI/InGame/Popups/GoodyHutPopup.xml

### Controls
- TitleLabel — Label
- DescriptionLabel — Label
- CloseButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## HallOfFame (InGame)
**File:** UI/InGame/Popups/HallOfFame.lua
**XML:** UI/InGame/Popups/HallOfFame.xml

### Controls
- GameItem — Grid
- Score — Label
- CivSymbol — Image
- LeaderStack — Stack
- LeaderName — Label
- SponsorName — Label
- WinningSponsorName — Label
- WinType — Label
- SettingStack — Stack
- MapType — Label
- MapSize — Label
- Difficulty — Label
- Speed — Label
- TimeStampStack — Stack
- StartEraTurns — Label
- TimeFinished — Label
- Background — Box
- BackButton — Button
- Title — Label
- ScrollPanel — ScrollPanel
- GameStack — Stack
- HallOfFameEmpty — Label

### Click Handlers
- OnBack() → triggered by BackButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerGameLobbyInvite.Add(OnMultiplayerGameInvite)
- Events.MultiplayerGameServerInvite.Add(OnMultiplayerGameInvite)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("MapUtilities")

---

## HealthInfo (InGame)
**File:** UI/InGame/Popups/HealthInfo.lua
**XML:** UI/InGame/Popups/HealthInfo.xml

### Controls
- HealthScroll — ScrollPanel
- HealthStack — Stack
- TotalHealth — Box
- TotalHealthValue — Label
- LocalCityHealth — Box
- LocalCityHealthTitle — Label
- LocalCityHealthValue — Label
- TradeRouteToggle — Button
- TradeRouteValue — Label
- TradeRouteStack — Stack
- VirtuesHealth — Box
- VirtuesHealthValue — Label
- FreeCityHealth — Box
- FreeCityHealthValue — Label
- HandicapHealth — Box
- HandicapHealthValue — Label
- CityHealthToggle — Button
- CityHealthValue — Label
- CityHealthStack — Stack
- UnhealthScroll — ScrollPanel
- UnhealthStack — Stack
- TotalUnhealth — Box
- TotalUnhealthValue — Label
- CityCountUnhealth — Box
- CityCountUnhealthTitle — Label
- CityCountUnhealthValue — Label
- OCityCountUnhealth — Box
- OCityCountUnhealthTitle — Label
- OCityCountUnhealthValue — Label
- PopulationUnhealth — Box
- PopulationUnhealthTitle — Label
- PopulationUnhealthValue — Label
- OPopulationUnhealth — Box
- OPopulationUnhealthTitle — Label
- OPopulationUnhealthValue — Label
- CityUnhealthToggle — Button
- CityUnhealthValue — Label
- CityUnhealthStack — Stack
- ResourcesScroll — ScrollPanel
- ResourcesStack — Stack
- TradeIncome — Box
- CityName — Label
- TradeIncomeValue — Label
- ResourceBox — Box
- ResourceName — Label
- ResourceValue — Label

### Click Handlers
- OnTradeRouteToggle() → triggered by TradeRouteToggle
- OnCityHealthToggle() → triggered by CityHealthToggle
- OnCityUnhealthToggle() → triggered by CityUnhealthToggle
- OnResourcesAvailableToggle() → triggered by ResourcesAvailableToggle
- OnResourcesImportedToggle() → triggered by ResourcesImportedToggle
- OnResourcesExportedToggle() → triggered by ResourcesExportedToggle
- OnResourcesLocalToggle() → triggered by ResourcesLocalToggle

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## Leaderboard (InGame)
**File:** UI/InGame/Popups/Leaderboard.lua
**XML:** UI/InGame/Popups/Leaderboard.xml

### Controls
- GameItem — Grid
- GlobalRank — Label
- Score — Label
- CivSymbol — Image
- LeaderName — Label
- SponsorName — Label
- WinningSponsorName — Label
- WinType — Label
- SettingStack — Stack
- MapType — Label
- MapSize — Label
- Difficulty — Label
- Speed — Label
- StartEraTurns — Label
- TimeFinished — Label
- Background — Box
- FrontEndFrame — Grid
- FriendsButton — Button
- FriendsHighlight — Grid
- PersonalButton — Button
- PersonalHighlight — Grid
- GlobalButton — Button
- GlobalHighlight — Grid
- LeaderboardPull — PullDown
- Title — Label
- BackButton — GridButton
- RefreshButton — GridButton
- ScoreScrollPanel — ScrollPanel
- GameStack — Stack
- LeaderboardStatus — Label

### Click Handlers
- OnBack() → triggered by BackButton
- OnCategory() → triggered by FriendsButton
- OnCategory() → triggered by PersonalButton
- OnCategory() → triggered by GlobalButton
- RefreshScores() → triggered by RefreshButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerGameLobbyInvite.Add(OnMultiplayerGameInvite)
- Events.MultiplayerGameServerInvite.Add(OnMultiplayerGameInvite)
- Events.Leaderboard_ScoresDownloaded.Add(OnLeaderboard_ScoresDownloaded)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions.lua")
- include("MapUtilities")

---

## LeagueOverview (InGame)
**File:** UI/InGame/Popups/LeagueOverview.lua
**XML:** UI/InGame/Popups/LeagueOverview.xml

### Controls
- LeagueOverviewPopup — Context
- ResolutionButton — Button
- BounceAnim — AlphaAnim
- BounceGrid — Grid
- Box — Box
- IconFrame — Image
- Icon — Image
- SubIconFrame — Image
- SubIconBG — Image
- SubIconShadow — Image
- SubIcon — Image
- SubIconHighlight — Image
- VoteBox — Box
- VoteCount — Label
- VoteUpButton — Button
- VoteDownButton — Button
- VoteStatus — Label
- AltIconFrame — Image
- AltIcon — Image
- AltSubIconFrame — Image
- AltSubIconBG — Image
- AltSubIconShadow — Image
- AltSubIcon — Image
- AltSubIconHighlight — Image
- ResolutionName — Label
- ResolutionChoiceButton — Button
- BounceAnim — AlphaAnim
- BounceGrid — Grid
- Box — Box
- ResolutionChoiceStack — Stack
- IconFrame — Image
- Icon — Image
- SubIconFrame — Image
- SubIconBG — Image
- SubIconShadow — Image
- SubIcon — Image
- SubIconHighlight — Image
- ResolutionChoiceName — Label
- ResolutionButton — Button
- BounceAnim — AlphaAnim
- BounceGrid — Grid
- Box — Box
- ResolutionName — Label
- Button — Button
- BounceAnim — AlphaAnim
- BounceGrid — Grid
- Box — Box
- ResolutionName — Label
- EffectStack — Stack
- EffectLabel — Label
- BGBlock — Box
- MainFrame — Grid
- TitleIcon — Image
- LeagueImage — Image
- TitleLabel — Label
- RenameButton — TextButton
- WorldCongressContent — Box
- VictorySessionLabel — Label
- VictoryVotesLabel — Label
- TurnsUntilVoteFrame — GridButton
- TurnsUntilVote — Label
- LeaderButton — Button
- LeaderFrame — Image
- LeaderIcon — Image
- LeaderVotes — Label
- LeaderSubIconFrame — Image
- LeaderSubIconBG — Image
- LeaderSubIconShadow — Image
- LeaderSubIcon — Image
- LeaderSubIconHighlight — Image
- LeaderScroll — Image
- LeaderSpy — Label
- MemberButton1 — Button
- MemberFrame1 — Image
- MemberIcon1 — Image
- MemberVotes1 — Label
- MemberSubIconFrame1 — Image
- MemberSubIconBG1 — Image
- MemberSubIconShadow1 — Image
- MemberSubIcon1 — Image
- MemberSubIconHighlight1 — Image
- MemberScroll1 — Image
- MemberSpy1 — Label
- MemberButton2 — Button
- MemberFrame2 — Image
- MemberIcon2 — Image
- MemberVotes2 — Label
- MemberSubIconFrame2 — Image
- MemberSubIconBG2 — Image
- MemberSubIconShadow2 — Image
- MemberSubIcon2 — Image
- MemberSubIconHighlight2 — Image
- MemberScroll2 — Image
- MemberSpy2 — Label
- MemberButton3 — Button
- MemberFrame3 — Image
- MemberIcon3 — Image
- MemberVotes3 — Label
- MemberSubIconFrame3 — Image
- MemberSubIconBG3 — Image
- MemberSubIconShadow3 — Image
- MemberSubIcon3 — Image
- MemberSubIconHighlight3 — Image
- MemberScroll3 — Image
- MemberSpy3 — Label
- MemberButton4 — Button
- MemberFrame4 — Image
- MemberIcon4 — Image
- MemberVotes4 — Label
- MemberSubIconFrame4 — Image
- MemberSubIconBG4 — Image
- MemberSubIconShadow4 — Image
- MemberSubIcon4 — Image
- MemberSubIconHighlight4 — Image
- MemberScroll4 — Image
- MemberSpy4 — Label
- MemberButton5 — Button
- MemberFrame5 — Image
- MemberIcon5 — Image
- MemberVotes5 — Label
- MemberSubIconFrame5 — Image
- MemberSubIconBG5 — Image
- MemberSubIconShadow5 — Image
- MemberSubIcon5 — Image
- MemberSubIconHighlight5 — Image
- MemberScroll5 — Image
- MemberSpy5 — Label
- MemberButton6 — Button
- MemberFrame6 — Image
- MemberIcon6 — Image
- MemberVotes6 — Label
- MemberSubIconFrame6 — Image
- MemberSubIconBG6 — Image
- MemberSubIconShadow6 — Image
- MemberSubIcon6 — Image
- MemberSubIconHighlight6 — Image
- MemberScroll6 — Image
- MemberSpy6 — Label
- MemberButton7 — Button
- MemberFrame7 — Image
- MemberIcon7 — Image
- MemberVotes7 — Label
- MemberSubIconFrame7 — Image
- MemberSubIconBG7 — Image
- MemberSubIconShadow7 — Image
- MemberSubIcon7 — Image
- MemberSubIconHighlight7 — Image
- MemberScroll7 — Image
- MemberSpy7 — Label
- MemberButton8 — Button
- MemberFrame8 — Image
- MemberIcon8 — Image
- MemberVotes8 — Label
- MemberSubIconFrame8 — Image
- MemberSubIconBG8 — Image
- MemberSubIconShadow8 — Image
- MemberSubIcon8 — Image
- MemberSubIconHighlight8 — Image
- MemberScroll8 — Image
- MemberSpy8 — Label
- MemberButton9 — Button
- MemberFrame9 — Image
- MemberIcon9 — Image
- MemberVotes9 — Label
- MemberSubIconFrame9 — Image
- MemberSubIconBG9 — Image
- MemberSubIconShadow9 — Image
- MemberSubIcon9 — Image
- MemberSubIconHighlight9 — Image
- MemberScroll9 — Image
- MemberSpy9 — Label
- MemberButton10 — Button
- MemberFrame10 — Image
- MemberIcon10 — Image
- MemberVotes10 — Label
- MemberSubIconFrame10 — Image
- MemberSubIconBG10 — Image
- MemberSubIconShadow10 — Image
- MemberSubIcon10 — Image
- MemberSubIconHighlight10 — Image
- MemberScroll10 — Image
- MemberSpy10 — Label
- MemberButton11 — Button
- MemberFrame11 — Image
- MemberIcon11 — Image
- MemberVotes11 — Label
- MemberSubIconFrame11 — Image
- MemberSubIconBG11 — Image
- MemberSubIconShadow11 — Image
- MemberSubIcon11 — Image
- MemberSubIconHighlight11 — Image
- MemberScroll11 — Image
- MemberSpy11 — Label
- MemberButton12 — Button
- MemberFrame12 — Image
- MemberIcon12 — Image
- MemberVotes12 — Label
- MemberSubIconFrame12 — Image
- MemberSubIconBG12 — Image
- MemberSubIconShadow12 — Image
- MemberSubIcon12 — Image
- MemberSubIconHighlight12 — Image
- MemberScroll12 — Image
- MemberSpy12 — Label
- MemberButton13 — Button
- MemberFrame13 — Image
- MemberIcon13 — Image
- MemberVotes13 — Label
- MemberSubIconFrame13 — Image
- MemberSubIconBG13 — Image
- MemberSubIconShadow13 — Image
- MemberSubIcon13 — Image
- MemberSubIconHighlight13 — Image
- MemberScroll13 — Image
- MemberSpy13 — Label
- MemberButton14 — Button
- MemberFrame14 — Image
- MemberIcon14 — Image
- MemberVotes14 — Label
- MemberSubIconFrame14 — Image
- MemberSubIconBG14 — Image
- MemberSubIconShadow14 — Image
- MemberSubIcon14 — Image
- MemberSubIconHighlight14 — Image
- MemberScroll14 — Image
- MemberSpy14 — Label
- MemberButton15 — Button
- MemberFrame15 — Image
- MemberIcon15 — Image
- MemberVotes15 — Label
- MemberSubIconFrame15 — Image
- MemberSubIconBG15 — Image
- MemberSubIconShadow15 — Image
- MemberSubIcon15 — Image
- MemberSubIconHighlight15 — Image
- MemberScroll15 — Image
- MemberSpy15 — Label
- MemberButton16 — Button
- MemberFrame16 — Image
- MemberIcon16 — Image
- MemberVotes16 — Label
- MemberSubIconFrame16 — Image
- MemberSubIconBG16 — Image
- MemberSubIconShadow16 — Image
- MemberSubIcon16 — Image
- MemberSubIconHighlight16 — Image
- MemberScroll16 — Image
- MemberSpy16 — Label
- MemberButton17 — Button
- MemberFrame17 — Image
- MemberIcon17 — Image
- MemberVotes17 — Label
- MemberSubIconFrame17 — Image
- MemberSubIconBG17 — Image
- MemberSubIconShadow17 — Image
- MemberSubIcon17 — Image
- MemberSubIconHighlight17 — Image
- MemberScroll17 — Image
- MemberSpy17 — Label
- MemberButton18 — Button
- MemberFrame18 — Image
- MemberIcon18 — Image
- MemberVotes18 — Label
- MemberSubIconFrame18 — Image
- MemberSubIconBG18 — Image
- MemberSubIconShadow18 — Image
- MemberSubIcon18 — Image
- MemberSubIconHighlight18 — Image
- MemberScroll18 — Image
- MemberSpy18 — Label
- MemberButton19 — Button
- MemberFrame19 — Image
- MemberIcon19 — Image
- MemberVotes19 — Label
- MemberSubIconFrame19 — Image
- MemberSubIconBG19 — Image
- MemberSubIconShadow19 — Image
- MemberSubIcon19 — Image
- MemberSubIconHighlight19 — Image
- MemberScroll19 — Image
- MemberSpy19 — Label
- MemberButton20 — Button
- MemberFrame20 — Image
- MemberIcon20 — Image
- MemberVotes20 — Label
- MemberSubIconFrame20 — Image
- MemberSubIconBG20 — Image
- MemberSubIconShadow20 — Image
- MemberSubIcon20 — Image
- MemberSubIconHighlight20 — Image
- MemberScroll20 — Image
- MemberSpy20 — Label
- MemberButton21 — Button
- MemberFrame21 — Image
- MemberIcon21 — Image
- MemberVotes21 — Label
- MemberSubIconFrame21 — Image
- MemberSubIconBG21 — Image
- MemberSubIconShadow21 — Image
- MemberSubIcon21 — Image
- MemberSubIconHighlight21 — Image
- MemberScroll21 — Image
- MemberSpy21 — Label
- VotesRemainingLabel — Label
- ProposalScrollPanel2 — ScrollPanel
- ProposalStack2 — Stack
- ActiveEffectsScrollPanel — ScrollPanel
- ActiveEffectsStack — Stack
- ResetButton — GridButton
- CommitButton — GridButton
- ViewAllResolutionsButton — GridButton
- WorldCongressNotStartedContent — Box
- LeagueNotFoundedString — Label
- CloseButton — TextButton
- ViewAllResolutionsPopup — Box
- ViewAllResolutionsScrollPanel — ScrollPanel
- ViewAllResolutionsStack — Stack
- ActiveResolutionsHeader2 — Button
- ActiveResolutionsHeaderLabel2 — Label
- ActiveResolutionStack2 — Stack
- PossibleResolutionsHeader2 — Button
- PossibleResolutionsHeaderLabel2 — Label
- InactiveResolutionStack2 — Stack
- DisabledResolutionsHeader2 — Button
- DisabledResolutionsHeaderLabel2 — Label
- DisabledResolutionStack2 — Stack
- ViewAllResolutionsCloseButton — GridButton
- ChooseProposalPopup — Box
- ChooseProposalScrollPanel — ScrollPanel
- ChooseProposalStack — Stack
- ActiveResolutionsHeader — Button
- ActiveResolutionsHeaderLabel — Label
- ActiveResolutionStack — Stack
- PossibleResolutionsHeader — Button
- PossibleResolutionsHeaderLabel — Label
- InactiveResolutionStack — Stack
- DisabledResolutionsHeader — Button
- DisabledResolutionsHeaderLabel — Label
- DisabledResolutionStack — Stack
- ChooseProposalCloseButton — GridButton
- ResolutionChoicePopup — Box
- ChoiceScrollPanel — ScrollPanel
- ResolutionChoiceStack — Stack
- CloseChoicePopupButton — TextButton
- ChangeNamePopup — Box
- ChangeNameError — Label
- NewName — EditBox
- ChangeNameButtonStack — Stack
- ChangeNameCancelButton — GridButton
- ChangeNameOKButton — GridButton
- ChooseConfirm — Box
- ConfirmText — Label
- ButtonStack — Stack
- ConfirmYes — GridButton
- ConfirmNo — GridButton

### Click Handlers
- OnClose() → triggered by CloseButton
- RenameLeague() → triggered by RenameButton
- (anonymous function) → triggered by buttonControl
- (anonymous function) → triggered by instance.ResolutionButton
- (anonymous function) → triggered by instance.ResolutionButton
- (anonymous function) → triggered by instance.ResolutionButton
- (anonymous function) → triggered by instance.ResolutionChoiceButton
- (anonymous function) → triggered by ViewAllResolutionsButton
- OnChangeNameOK() → triggered by ChangeNameOKButton
- CloseRenameLeaguePopup() → triggered by ChangeNameCancelButton
- CloseViewAllResolutionsPopup() → triggered by ViewAllResolutionsCloseButton
- CloseProposeResolutionPopup() → triggered by ChooseProposalCloseButton
- CloseResolutionChoicePopup() → triggered by CloseChoicePopupButton
- (anonymous function) → triggered by self.ResetButton
- (anonymous function) → triggered by self.CommitButton
- (anonymous function) → triggered by instance.VoteUpButton
- (anonymous function) → triggered by instance.VoteUpButton
- (anonymous function) → triggered by instance.VoteDownButton
- (anonymous function) → triggered by instance.VoteDownButton
- (anonymous function) → triggered by instance.VoteUpButton
- (anonymous function) → triggered by instance.VoteUpButton
- (anonymous function) → triggered by instance.VoteDownButton
- (anonymous function) → triggered by instance.VoteDownButton
- (anonymous function) → triggered by ResetButton
- (anonymous function) → triggered by CommitButton
- (anonymous function) → triggered by instance.ResolutionButton
- OnConfirmYes() → triggered by ConfirmYes
- OnConfirmNo() → triggered by ConfirmNo

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)
- Events.SerialEventLeagueScreenDirty.Add(UpdatePartial)
- LuaEvents.AdditionalInformationDropdownGatherEntries.Add(function(entries) if (not Game.IsOption("GAMEOPTION_NO_LEAGUES")) then table.insert(entries, { text = Locale.Lookup("TXT_KEY_LEAGUE_OVERVIEW"), call = function() Events.SerialEventGameMessagePopup{ Type = ButtonPopupTypes.BUTTONPOPUP_LEAGUE_OVERVIEW, }; end…)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("CommonBehaviors")

---

## LeagueProjectPopup (InGame)
**File:** UI/InGame/Popups/LeagueProjectPopup.lua
**XML:** UI/InGame/Popups/LeagueProjectPopup.xml

### Controls
- RewardTierBox — Box
- RewardTierLabel — Label
- PlayerEntryBox — Box
- IconFrame — Image
- Portrait — Image
- CivIconFrame — Image
- CivIconBG — Image
- CivIconShadow — Image
- CivIcon — Image
- CivIconHighlight — Image
- PlayerNameText — Label
- ScoreText — Label
- RewardIconsText — Label
- BackgroundImage — Image
- PresentsLabel — Label
- ListNameLabel — Label
- PlayerListScrollPanel — ScrollPanel
- PlayerListStack — Stack
- ProjectInfoLabel — Label
- CloseButton — TextButton

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")

---

## LeagueSplash (InGame)
**File:** UI/InGame/Popups/LeagueSplash.lua
**XML:** UI/InGame/Popups/LeagueSplash.xml

### Controls
- TitleLabel — Label
- LeagueImage — Image
- CloseButton — GridButton
- DescriptionBox — Box
- DescriptionScrollPanel — ScrollPanel
- DescriptionLabel — Label
- ThisEraLabel — Label
- NextEraLabel — Label

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## MilitaryOverview (InGame)
**File:** UI/InGame/Popups/MilitaryOverview.lua
**XML:** UI/InGame/Popups/MilitaryOverview.xml

### Controls
- AlphaAnim — AlphaAnim
- BGBlock — Box
- CloseButton — Button
- Title — Label
- SortName — GridButton
- SortStatus — GridButton
- SortMovement — GridButton
- SortMoves — GridButton
- SortStrength — GridButton
- SortRanged — GridButton
- SupplyStack — Stack
- HandicapSupply — Box
- HandicapSupplyValue — Label
- CitiesSupply — Box
- CitiesSupplyValue — Label
- PopulationSupply — Box
- PopulationSupplyValue — Label
- SupplyCap — Box
- SupplyCapValue — Label
- SupplyUse — Box
- SupplyUseValue — Label
- SupplyRemaining — Box
- SupplyRemainingValue — Label
- SupplyDeficit — Box
- SupplyDeficitValue — Label
- DeficitPenalty — Box
- SupplyDeficitPenaltyValue — Label
- ScrollPanel — ScrollPanel
- ScrollBar — ScrollBar
- MainStack — Stack
- MilitaryStack — Stack
- CivilianSeperator — Grid
- CivilianStack — Stack
- OrbitalSeperator — Grid
- OrbitalStack — Stack
- Root — Box
- Button — Button
- SelectionFrame — Grid
- HealthBar — Bar
- UnitName — Label
- PromotionIndicator — AlphaAnim
- Status — Label
- MovementPip — Label
- Movement — Label
- Strength — Label
- RangedAttack — Label

### Click Handlers
- OnClose() → triggered by CloseButton
- UnitClicked() → triggered by instance.Button
- OnSort() → triggered by SortName
- OnSort() → triggered by SortStatus
- OnSort() → triggered by SortMovement
- OnSort() → triggered by SortMoves
- OnSort() → triggered by SortStrength
- OnSort() → triggered by SortRanged

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## NewEraPopup (InGame)
**File:** UI/InGame/Popups/NewEraPopup.lua
**XML:** UI/InGame/Popups/NewEraPopup.xml

### Controls
- EraImage — Image
- TitleLabel — Label
- CloseButton — GridButton
- DescriptionLabel — Label

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## NotificationLogPopup (InGame)
**File:** UI/InGame/Popups/NotificationLogPopup.lua
**XML:** UI/InGame/Popups/NotificationLogPopup.xml

### Controls
- Button — GridButton
- NotificationTurnText — Label
- TextStack — Stack
- NotificationText — Label
- CloseButton — Button
- NotificationScrollPanel — ScrollPanel
- NotificationButtonStack — Stack

### Click Handlers
- NotificationSelected() → triggered by controlTable.Button
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## PlotBonusPopup (InGame)
**File:** UI/InGame/Popups/PlotBonusPopup.lua
**XML:** UI/InGame/Popups/PlotBonusPopup.xml

### Controls
- AlphaAnim — AlphaAnim
- Content — Grid
- Banner — Image
- TitleLabel — Label
- DetailsLabel — Label
- CloseButton — GridButton

### Click Handlers
- ClosePopup() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## ProductionPopup (InGame)
**File:** UI/InGame/Popups/ProductionPopup.lua
**XML:** UI/InGame/Popups/ProductionPopup.xml

### Controls
- PlotSelectButtonAnchor — WorldAnchor
- PlotSelectAnchoredButton — Button
- WonderIcon — Image
- Top — Container
- Button — GridButton
- ProductionButtonImage — Image
- UnitName — Label
- UnitStats — Label
- NumTurns — Label
- RecommendationStack — Stack
- ScienceRecommendation — Image
- CultureRecommendation — Image
- GrowthRecommendation — Image
- EconomicRecommendation — Image
- MilitaryRecommendation — Image
- InvisibleCivilopediaButton — Button
- Backdrop — Grid
- ScrollPanel — ScrollPanel
- ScrollBar — ScrollBar
- StackOStacks — Stack
- UnitButton — GridButton
- UnitButtonLabel — Label
- UnitButtonPlus — Label
- UnitButtonStack — Stack
- BuildingsButton — GridButton
- BuildingsButtonLabel — Label
- BuildingsButtonPlus — Label
- BuildingButtonStack — Stack
- WondersButton — GridButton
- WondersButtonLabel — Label
- WondersButtonPlus — Label
- WonderButtonStack — Stack
- OtherButton — GridButton
- OtherButtonLabel — Label
- OtherButtonPlus — Label
- OtherButtonStack — Stack
- FixScrollArea — Line
- CancelButton — GridButton
- CancelLabel — Label
- CancelIcon — Image
- CurrentProductionPanel — Grid
- ProductionImage — Image
- ProductionItemName — Label
- ProductionUnitStats — Label
- ProductionNumTurns — Label

### Click Handlers
- OnUnitHeaderSelected() → triggered by UnitButton
- OnBuildingHeaderSelected() → triggered by BuildingsButton
- OnWonderHeaderSelected() → triggered by WondersButton
- OnOtherHeaderSelected() → triggered by OtherButton
- GetProdHelp() → triggered by controlTable.InvisibleCivilopediaButton
- ProductionSelected() → triggered by controlTable.Button
- OnClose() → triggered by CancelButton
- OnPlotSelectedForProject() → triggered by controlTable.PlotSelectAnchoredButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.SerialEventCityScreenDirty.Add(OnDirty)
- Events.SerialEventCityInfoDirty.Add(OnDirty)
- Events.SerialEventGameDataDirty.Add(OnDirty)
- Events.SerialEventUnitInfoDirty.Add(OnDirty)
- Events.UnitSelectionChanged.Add(OnDirty)
- Events.UnitGarrison.Add(OnDirty)
- Events.UnitEmbark.Add(OnDirty)
- Events.SerialEventCityDestroyed.Add(OnCityDestroyed)
- Events.SerialEventCityCaptured.Add(OnCityDestroyed)
- Events.SerialEventExitCityScreen.Add(OnClose)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- Events.NotificationAdded.Add(OnNotificationAdded)
- Events.PlayerProcessingTurnEnd.Add(OnPlayerProcessingTurnEnd)
- LuaEvents.SubDiploPanelOpen.Add(OnSubDiploPanelOpen)
- LuaEvents.CityQueueDirty.Add(OnDirty)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("InfoTooltipInclude")

---

## QuestCompletePopup (InGame)
**File:** UI/InGame/Popups/QuestCompletePopup.lua
**XML:** UI/InGame/Popups/QuestCompletePopup.xml

### Controls
- AlphaAnim — AlphaAnim
- Popup — Grid
- TitleText — Label
- Banner — Image
- QuestName — Label
- TextStack — Stack
- EpilogueText — Label
- RewardHeader — Label
- RewardsStack — Stack
- CloseButton — Button
- ConfirmButton — GridButton
- Content — Container
- Reward — Label

### Click Handlers
- HideWindow() → triggered by CloseButton
- HideWindow() → triggered by ConfirmButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## QuestLogPopup (InGame)
**File:** UI/InGame/Popups/QuestLogPopup.lua
**XML:** UI/InGame/Popups/QuestLogPopup.xml

### Controls
- BackDrop — Box
- Panel — Grid
- CloseButton — Button
- TabRow — Box
- QuestsTab — GridButton
- QuestTabUpdatedBadge — Grid
- QuestTabUpdatedLabel — Label
- VictoryTab — GridButton
- VictoryTabUpdatedBadge — Grid
- VictoryTabUpdatedLabel — Label
- OptionsPanel — Grid
- FilterShowCompleted — CheckBox
- FilterShowFailed — CheckBox
- MainContentScrollPanel — ScrollPanel
- MainContentStack — Stack
- MainContentScrollBar — ScrollBar
- NoQuestsLabel — Label
- Top — Container
- ActiveControls — Container
- ActiveExpandButton — GridButton
- ActiveBannerImage — Image
- ActiveExpandButtonLabel — Label
- ActiveObjectivesContracted — Image
- ActiveObjectivesExpanded — Image
- InactiveControls — Container
- InactiveExpandButton — GridButton
- InactiveBannerImage — Image
- InactiveExpandButtonLabel — Label
- InactiveObjectivesContracted — Image
- InactiveObjectivesExpanded — Image
- UpdatedIcon — Image
- Top — Container
- ActiveControls — Container
- ActiveExpandButton — GridButton
- ActiveExpandButtonLabel — Label
- ActiveCivStack — Stack
- ActiveObjectivesContracted — Image
- ActiveObjectivesExpanded — Image
- InactiveControls — Container
- InactiveExpandButton — GridButton
- InactiveExpandButtonLabel — Label
- InactiveCivStack — Stack
- InactiveObjectivesContracted — Image
- InactiveObjectivesExpanded — Image
- PortraitImage — Image
- UpdatedIcon — Image
- Content — Container
- Header — Label
- Reward — Label
- Content — Container
- Highlight — Grid
- ActiveControls — Container
- ActiveCompleteLabel — Label
- ActiveIncompleteLabel — Label
- ActiveCheckBox — Image
- ActiveFocusButton — GridButton
- InactiveControls — Container
- InactiveCompleteLabel — Label
- InactiveIncompleteLabel — Label
- InactiveCheckBox — Image
- InactiveFocusButton — GridButton
- Grid — Container
- Label — Label
- PortraitBacking — Image
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- VictoryProgress — TextureBar
- First — Image
- PortraitBacking — Image
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- VictoryProgress — TextureBar

### Click Handlers
- OnClose() → triggered by CloseButton
- (anonymous function) → triggered by expandButton
- (anonymous function) → triggered by focusButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("TabSupport")
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")
- include("UIExtras")
- include("GameplayUtilities")

---

## QuestPopup (InGame)
**File:** UI/InGame/Popups/QuestPopup.lua
**XML:** UI/InGame/Popups/QuestPopup.xml

### Controls
- AlphaAnim — AlphaAnim
- PopupFrame — Grid
- CloseButton — Button
- TitleText — Label
- StoryStack — Stack
- BodyContainer — Container
- Image — Image
- BodyText — Label
- ChoicesStack — Stack
- RadioOption1 — RadioButton
- RadioOption2 — RadioButton
- RadioOption3 — RadioButton
- AcceptButton — GridButton

### Click Handlers
- HideWindow() → triggered by CloseButton
- OnAcceptButton() → triggered by AcceptButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("SupportFunctions")

---

## Ranking (InGame)
**File:** UI/InGame/Popups/Ranking.lua
**XML:** UI/InGame/Popups/Ranking.xml

### Controls
- Title — Label
- MainScroll — ScrollPanel
- MainStack — Stack
- MainStack — Button
- SelectHighlight — Grid
- MyStack — Stack
- LeaderScore — Label
- HorizontalStack — Stack
- Number — Label
- LeaderName — Label
- LeaderQuote — Label

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## ReligionOverview (InGame)
**File:** UI/InGame/Popups/ReligionOverview.lua
**XML:** UI/InGame/Popups/ReligionOverview.xml

### Controls
- BackDrop — Box
- Panel — Grid
- CloseButton — Button
- PlayerReligion — Box
- PlayerBeliefsLabel — Label
- PlayerBeliefsScrollPanel — ScrollPanel
- PlayerBeliefsStack — Stack
- BeliefCategoriesScrollPanel — ScrollPanel
- BeliefCategoriesStack — Stack
- AvailableBeliefsLabel — Label
- AvailableBeliefsStack — Stack
- ConfirmPopup — Box
- ConfirmLabel — Label
- NoButton — GridButton
- YesButton — GridButton
- Name — Label
- Description — Label
- Name — Label
- Button — GridButton
- Name — Label
- Description — Label
- Cost — Label

### Click Handlers
- (anonymous function) → triggered by control.Button
- (anonymous function) → triggered by YesButton
- (anonymous function) → triggered by NoButton
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.SerialEventGameDataDirty.Add(UpdateWindow)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")

---

## ReplayViewer (InGame)
**File:** UI/InGame/Popups/ReplayViewer.lua
**XML:** UI/InGame/Popups/ReplayViewer.xml

### Controls
- Base — Box
- MessageText — Label
- MessageText2 — Label
- Separator — Line
- LineSegment — Line
- GraphLegend — Box
- LegendIcon — Image
- LegendLine — Line
- LegendName — Label
- ShowHide — CheckBox
- FrontEndReplayViewer — Grid
- BackButton — Button
- MainPanel — Box
- ReplayInfoPulldown — PullDown
- MessagesPanel — Grid
- ReplayMessageScrollPanel — ScrollPanel
- ReplayMessageStack — Stack
- GraphsPanel — Box
- GraphLegendScrollPanel — ScrollPanel
- GraphLegendStack — Stack
- GraphDisplay — Box
- GraphCanvas — Box
- HorizontalLabel1 — Label
- HorizontalLabel2 — Label
- HorizontalLabel3 — Label
- HorizontalLabel4 — Label
- HorizontalLabel5 — Label
- VerticalLabel7 — Label
- VerticalLabel6 — Label
- VerticalLabel5 — Label
- VerticalLabel4 — Label
- VerticalLabel3 — Label
- VerticalLabel2 — Label
- VerticalLabel1 — Label
- VerticalMouseCrosshair — Line
- HorizontalMouseCrosshair — Line
- VerticalMouseGuide — Line
- HorizontalMouseGuide — Line
- NoGraphData — Label
- GraphDataSetPulldown — PullDown
- MapPanel — Box
- ReplayMap — ReplayMap
- TurnLabel — Label
- TurnSlider — Slider
- PlayPauseButton — GridButton

### Click Handlers
- OnBack() → triggered by BackButton
- OnPausePlay() → triggered by PlayPauseButton
- (anonymous function) → triggered by controlTable.Button
- (anonymous function) → triggered by controlTable.Button

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.ReplayViewer_LoadReplay.Add(function(file) print("Loading Replay - " .. file); g_ReplayInfo = UI.GetReplayInfo(file); Refresh(); end)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")
- include("GameCalendarUtilities.lua")

---

## RetireConfirmPopup (InGame)
**File:** UI/InGame/Popups/RetireConfirmPopup.lua
**XML:** UI/InGame/Popups/RetireConfirmPopup.xml

### Controls
- RetireConfirmPopup — Box
- Message — Label
- ButtonStack — Stack
- Yes — GridButton
- No — GridButton

### Click Handlers
- OnYes() → triggered by Yes
- OnNo() → triggered by No

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## SetCityName (InGame)
**File:** UI/InGame/Popups/SetCityName.lua
**XML:** UI/InGame/Popups/SetCityName.xml

### Controls
- Background — Box
- Stack — Stack
- CityLabel — Label
- TextDescription — Label
- CityEditbox — Box
- EditCityName — EditBox
- CancelButton — GridButton
- AcceptButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton
- OnAccept() → triggered by AcceptButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCancel)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## SetUnitName (InGame)
**File:** UI/InGame/Popups/SetUnitName.lua
**XML:** UI/InGame/Popups/SetUnitName.xml

### Controls
- Background — Box
- Stack — Stack
- UnitLabel — Label
- UnitEditbox — Grid
- EditUnitName — EditBox
- Title — Label
- CancelButton — GridButton
- AcceptButton — GridButton

### Click Handlers
- OnCancel() → triggered by CancelButton
- OnAccept() → triggered by AcceptButton
- Validate() → triggered by EditUnitName

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCancel)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## StationGreetingPopup (InGame)
**File:** UI/InGame/Popups/StationGreetingPopup.lua
**XML:** UI/InGame/Popups/StationGreetingPopup.xml

### Controls
- BGBlock — Box
- AlphaAnim — AlphaAnim
- Window — Grid
- WindowHeader — Grid
- TitleLabel — Label
- HeaderSeparator — Grid
- ContentStack — Stack
- DescriptionLabel — Label
- CloseButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("StationHelper")

---

## TechAwardPopup (InGame)
**File:** UI/InGame/Popups/TechAwardPopup.lua
**XML:** UI/InGame/Popups/TechAwardPopup.xml

### Controls
- BGBlock — Box
- AlphaAnim — AlphaAnim
- OuterGrid — Grid
- TitleLabel — Label
- Banner — Image
- ContentStack — Stack
- TechName — Label
- TechQuote — Label
- BonusStack — Stack
- B1_back — Image
- B1 — Button
- B2_back — Image
- B2 — Button
- B3_back — Image
- B3 — Button
- B4_back — Image
- B4 — Button
- B5_back — Image
- B5 — Button
- TechHelp — Label
- TechIcon — Image
- ContinueButton — GridButton

### Click Handlers
- OnContinueButtonClicked() → triggered by ContinueButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnTechAwardActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("TechButtonInclude")

---

## TextPopup (InGame)
**File:** UI/InGame/Popups/TextPopup.lua
**XML:** UI/InGame/Popups/TextPopup.xml

### Controls
- Grid — Grid
- BottomImage — Image
- DescriptionLabel — Label
- CloseButton — GridButton

### Click Handlers
- OnCloseButtonClicked() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnCloseButtonClicked)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## TradeRouteHelpers (InGame)
**File:** UI/InGame/Popups/TradeRouteHelpers.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## TradeRouteOverview (InGame)
**File:** UI/InGame/Popups/TradeRouteOverview.lua
**XML:** UI/InGame/Popups/TradeRouteOverview.xml

### Controls
- Root — Box
- Domain_Land — Image
- Domain_Sea — Image
- FromCivIcon — Image
- FromCity — Label
- ToCivIcon — Image
- ToSite — Label
- TurnsLeft — Label
- AutoRenew — CheckBox
- TradeRouteInfo — Label
- CloseButton — Button
- CivIcon — Image
- TabContainer — Box
- TabButtonYourTR — GridButton
- TabButtonAvailableTR — GridButton
- TabButtonTRWithYou — GridButton
- Domain — GridButton
- FromOwnerHeader — GridButton
- FromCityHeader — GridButton
- ToOwnerHeader — GridButton
- ToCityHeader — GridButton
- TurnsLeft — GridButton
- AutoRenew — GridButton
- TradeRouteInfos — Box
- MainScroll — ScrollPanel
- MainScrollBar — ScrollBar
- MainStack — Stack

### Click Handlers
- (anonymous function) → triggered by v.Button
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopupMessage)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("TabSupport")
- include("InstanceManager")
- include("TradeRouteHelpers")

---

## TutorialPopup (InGame)
**File:** UI/InGame/Popups/TutorialPopup.lua
**XML:** UI/InGame/Popups/TutorialPopup.xml

### Controls
- OuterGrid — Grid
- TitleLabel — Label
- StepsContainer — Container
- PanelBacking — Grid
- StepsScrollPanel — ScrollPanel
- StepsStack — Stack
- StepsScrollBar — ScrollBar
- ProTipBox — Grid
- ProTip — Label
- ProceedButton — GridButton
- ProceedButtonText — Label
- Image — Image
- Highlights — Container
- Content — Grid
- StepNumberLabel — Label
- StepTextLabel — Label
- Content — Container
- Image — Image
- StepNumberLabel — Label

### Click Handlers
- HideWindow() → triggered by CloseButton
- Proceed() → triggered by ProceedButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")

---

## UnitUpgradePopup (InGame)
**File:** UI/InGame/Popups/UnitUpgradePopup.lua
**XML:** UI/InGame/Popups/UnitUpgradePopup.xml

### Controls
- UnitSelectBG — Grid
- TabRow — Container
- FilterAvail — GridButton
- FilterAvailBadge — Grid
- FilterAvailLabel — Label
- FilterAll — GridButton
- FilterAllBadge — Grid
- FilterAllLabel — Label
- FilterMelee — GridButton
- FilterMeleeBadge — Grid
- FilterMeleeLabel — Label
- FilterRanged — GridButton
- FilterRangedBadge — Grid
- FilterRangedLabel — Label
- FilterNaval — GridButton
- FilterNavalBadge — Grid
- FilterNavalLabel — Label
- FilterHover — GridButton
- FilterHoverBadge — Grid
- FilterHoverLabel — Label
- FilterAir — GridButton
- FilterAirBadge — Grid
- FilterAirLabel — Label
- BackBlackOutter — Box
- BackGrayInner — Box
- CardScroll — ScrollPanel
- CardStack — Stack
- UnitUpgradeBG — Box
- UnitImageContainer — Container
- PadImage — Image
- ParticleAreaBack — AlphaAnim
- UnitPreviewBackground — Image
- UnitPreview — Button
- ParticleAreaFront — AlphaAnim
- PurchaseCostArea — Grid
- PurchaseCostLabel — Label
- PurchaseCostText — Label
- AbilitiesScroll — ScrollPanel
- StatStack — Stack
- Range — Label
- RangedStrength — Label
- Strength — Label
- Movement — Label
- AbilitiesBG — Grid
- AbilitiesLabel — Label
- AbilitiesStack — Stack
- AffinityIcon — Image
- AffinityName — Label
- UnitPerkGrid — Grid
- UpgradeSideBG — Box
- UpgradeSideInnerBG — Box
- LevelUpHeaderGrid — Grid
- UpgradeCircleBG — Image
- ChooseRing1 — Image
- ChooseRing2 — Image
- UpgradeCircleCenter — Box
- NewUpgradeArrow — Image
- UpgradeInfoHeader — Label
- BigRomanNumber — Image
- PerkSelectArea — Grid
- UpgradeAndPerkHeader — Label
- PerkStack — Stack
- PerkLine — Line
- AcceptUpgradeButton — GridButton
- IgnoreUpgradeButton — GridButton
- HeaderYieldStack — Stack
- MyHarmonyContainer — Grid
- MyHarmonyLabel — Label
- MyPurityContainer — Grid
- MyPurityLabel — Label
- MySupremacyContainer — Grid
- MySupremacyLabel — Label
- HeaderText — Label
- CloseButton — Button
- UpgradeCloseButton — Button
- Content — Button
- Movement — Label
- Strength — Label
- RangedStrength — Label
- Portrait — Image
- Slot1 — Image
- Num1 — Image
- Alpha1 — AlphaAnim
- PerkButton1 — Button
- PerkIcon1 — Image
- Slot2 — Image
- Num2 — Image
- Alpha2 — AlphaAnim
- PerkButton2 — Button
- PerkIcon2 — Image
- Slot3 — Image
- Num3 — Image
- Alpha3 — AlphaAnim
- PerkButton3 — Button
- PerkIcon3 — Image
- ReqTech — Box
- TechIcon — Image
- TechIconHighlight — Image
- UnitName — Label
- Button — Button
- Icon — Image
- HighlightIcon — Image
- Info — Label
- Content — BoxButton
- Stack — Stack
- ClickBlocker — Box
- Icon — Image
- DescriptionBox — Box
- Selected — AlphaAnim
- DescriptionScroll — ScrollPanel
- Description — Label
- Text — Label
- Content — SlideAnim
- Alpha — AlphaAnim
- Sparkle — Box

### Click Handlers
- OnAcceptPerk() → triggered by AcceptUpgradeButton
- OnIgnorePerk() → triggered by IgnoreUpgradeButton
- (anonymous function) → triggered by instance.Content
- (anonymous function) → triggered by instance.Button
- (anonymous function) → triggered by instance.Content
- (anonymous function) → triggered by instance.Content
- (anonymous function) → triggered by instance.Content
- OnClose() → triggered by CloseButton
- OnUpgradeClose() → triggered by UpgradeCloseButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.NotificationAdded.Add(OnNotificationAdded)
- Events.NotificationRemoved.Add(OnNotificationRemoved)
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.SerialEventUnitUpgradeScreenDirty.Add(OnRefreshData)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- LuaEvents.GameDebug_Return.Add(OnGameDebugReturn)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("AffinityInclude")
- include("IconSupport")
- include("InstanceManager")
- include("InfoTooltipInclude")
- include("MathHelpers")
- include("SupportFunctions")
- include("TabSupport")
- include("UIExtras")

---

## VictoryProgress (InGame)
**File:** UI/InGame/Popups/VictoryProgress.lua
**XML:** UI/InGame/Popups/VictoryProgress.xml

### Controls
- RowStack — Stack
- IconFrame — Image
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- IconOut — Image
- ConqueredCivSmallFrame — Image
- ConqueredCivIconBG — Image
- ConqueredCivIconShadow — Image
- ConqueredCivIcon — Image
- TeamID — Label
- Civ — Box
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- IconOut — Image
- Name — Label
- ApolloIcon — Image
- Booster1 — Image
- Booster2 — Image
- Booster3 — Image
- Cockpit1 — Image
- Chamber1 — Image
- Engine1 — Image
- Civ — Grid
- ProjectedVotes — Label
- CivVotes — Label
- MinorVotes — Label
- LiberatedCSVotes — Label
- LastVoteCiv — Container
- LastVoteCivIconBG — Image
- LastVoteCivIconShadow — Image
- LastVoteCivIcon — Image
- IconFrame — Image
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- IconOut — Image
- UNIcon — Image
- Name — Label
- RowStack — Stack
- IconFrame — Image
- IconBG — Image
- IconShadow — Image
- Icon — Image
- IconHL — Image
- IconFrameGlow — AlphaAnim
- IconDark — Image
- Civ — Box
- Portrait — Image
- CivFrame — Image
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- IconOut — Image
- Name — Label
- Score — Label
- Icon — Image
- ScoreDetails — TextButton
- TimeStack — Box
- RemainingTurns — Label
- ScoreLabelStack — Stack
- TechLabel — Label
- FutureTechLabel — Label
- PolicyLabel — Label
- FuturePoliciesLabel — Label
- ReligionLabel — Label
- VPLabel1 — Label
- VPLabel2 — Label
- VPLabel3 — Label
- VPLabel4 — Label
- ScoreDetailsStack — Stack
- Cities — Label
- Population — Label
- Land — Label
- Wonders — Label
- TechDetailsBox — Box
- Tech — Label
- FutureTechBox — Box
- FutureTech — Label
- PolicyBox — Box
- Policies — Label
- FuturePoliciesBox — Box
- FuturePolicies — Label
- GreatWorks — Label
- ReligionBox — Box
- Religion — Label
- ScenarioBox1 — Box
- Scenario1 — Label
- ScenarioBox2 — Box
- Scenario2 — Label
- ScenarioBox3 — Box
- Scenario3 — Label
- ScenarioBox4 — Box
- Scenario4 — Label
- Score — Label
- TimeVictoryDisabledBox — Box
- BackButton — GridButton
- SpaceRaceClose — GridButton
- DiploClose — GridButton
- ScoreClose — GridButton
- YourDetails — Stack
- DominationLabel — Label
- DominationVictoryProgress — Box
- DominationScrollPanel — ScrollPanel
- DominationStack — Stack
- DominationDisabledLabel — Label
- TechBox — Box
- SpaceInfo — Label
- ScienceVictoryProgress — Box
- TechProgress — TextureBar
- BubblesAnim — ScrollAnim
- ApolloIcon — Image
- TechIconAnim — AlphaAnim
- ApolloProject — Stack
- Booster1 — Image
- Booster2 — Image
- Booster3 — Image
- Cockpit1 — Image
- Chamber1 — Image
- Engine1 — Image
- SpaceRaceDetails — TextButton
- ScienceVictoryDisabled — Label
- DiploBox — Box
- UNInfo — Label
- DiploVictoryProgress — Box
- UNIconFrame — Box
- UNIcon — Image
- TurnsUntilSessionLabel — Label
- VotesNeededLabel — Label
- VotesHaveLabel — Label
- TurnsUntilSession — Label
- VotesNeeded — Label
- VotesHave — Label
- DiploVictoryDisabled — Label
- CultureBox — Box
- CultureLabel — Label
- CultureVictoryProgress — Box
- CultureScrollPanel — ScrollPanel
- CultureStack — Stack
- CultureVictoryDisabled — Label
- SpaceRaceScreen — Box
- ScrollPanel — ScrollPanel
- TechStack — Stack
- DiploScreen — Box
- DiploScrollPanel — ScrollPanel
- DiploStack — Stack
- TotalDiploVotes — Label
- NeededVotes — Label
- ScoreScreen — Box
- ScoreScrollPanel — ScrollPanel
- ScoreStack — Stack

### Click Handlers
- OnBack() → triggered by BackButton
- OnSpaceRaceDetails() → triggered by SpaceRaceDetails
- OnDiploDetails() → triggered by DiploDetails
- OnCultureDetails() → triggered by CultureDetails
- OnScoreDetails() → triggered by ScoreDetails
- OnDiploClose() → triggered by DiploClose
- OnScoreClose() → triggered by ScoreClose

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.TechAcquired.Add(CountPreReqsAcquired)
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnBack)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")

---

## VirtuesPopup (InGame)
**File:** UI/InGame/Popups/VirtuesPopup.lua
**XML:** UI/InGame/Popups/VirtuesPopup.xml

### Controls
- BackDrop — Box
- Panel — Grid
- CloseButton — Button
- VirtueCategoryStack — Stack
- VirtueDepthStack — Stack
- ConfirmPopup — Box
- PopupWindow — Grid
- MainBodyText — Stack
- ConfirmLabel — Label
- KickerLabel — Label
- ButtonStack — Stack
- NoButton — GridButton
- YesButton — GridButton
- BaseBar — Image
- ProgressBar — Image
- Bracket — Grid
- KickerIcon — Image
- VirtueCategory — Box
- Header — Image
- Name — Label
- Background — Image
- BaseBar — Image
- ProgressBar — Image
- Bracket — Grid
- KickerIcon — Image
- VirtueButton — Button
- VirtueIcon — Image
- MainLine — Line
- LeftLine — Line
- RightLine — Line

### Click Handlers
- OnVirtueRootClicked() → triggered by virtueControl.VirtueButton
- (anonymous function) → triggered by virtueControl.VirtueButton
- OnVirtueClicked() → triggered by virtueControl.VirtueButton
- (anonymous function) → triggered by virtueControl.VirtueButton
- (anonymous function) → triggered by YesButton
- (anonymous function) → triggered by NoButton
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.EventPoliciesDirty.Add(UpdateWindow)
- Events.GameplaySetActivePlayer.Add(OnVirturesActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")
- include("InfoTooltipInclude")

---

## VoteResultsPopup (InGame)
**File:** UI/InGame/Popups/VoteResultsPopup.lua
**XML:** UI/InGame/Popups/VoteResultsPopup.xml

### Controls
- PlayerEntryBox — Box
- Portrait — Image
- IconBG — Image
- IconShadow — Image
- Icon — Image
- PlayerNameBox — Box
- PlayerNameText — Label
- VoteCastBox — Box
- VoteCastText — Label
- BallotIconBG — Image
- BallotIconShadow — Image
- BallotIcon — Image
- UNIcon — Image
- VotesText — Label
- VoteResultsLabel — Label
- VotesNeededLabel — Label
- PrelimElectionLabel — Label
- PlayerHeader — Label
- PlayerListScrollPanel — ScrollPanel
- PlayerListStack — Stack
- CloseButton — TextButton

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")

---

## WhosWinningPopup (InGame)
**File:** UI/InGame/Popups/WhosWinningPopup.lua
**XML:** UI/InGame/Popups/WhosWinningPopup.xml

### Controls
- PlayerEntryBox — Box
- Portrait — Image
- CivIconBG — Image
- CivIconShadow — Image
- Icon — Image
- PlayerNameText — Label
- ScoreText — Label
- PresentsLabel — Label
- ListNameLabel — Label
- PlayerListScrollPanel — ScrollPanel
- PlayerListStack — Stack
- CloseButton — GridButton

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("IconSupport")

---

## WonderPopup (InGame)
**File:** UI/InGame/Popups/WonderPopup.lua
**XML:** UI/InGame/Popups/WonderPopup.xml

### Controls
- CloseButton — Button
- PanningAnimation — SlideAnim
- WonderSplash — Image
- WonderIcon — Image
- Title — Label
- Stats — Label
- Quote — Label

### Click Handlers
- OnClose() → triggered by CloseButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnClose)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")

---

## AnnexCityPopup (InGame)
**File:** UI/InGame/PopupsGeneric/AnnexCityPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GameplaySetActivePlayer.Add(HideWindow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## BarbarianRansomPopup (InGame)
**File:** UI/InGame/PopupsGeneric/BarbarianRansomPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## CityPlotManagementPopup (InGame)
**File:** UI/InGame/PopupsGeneric/CityPlotManagementPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GameplaySetActivePlayer.Add(HideWindow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmCityTaskPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmCityTaskPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmCommandPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmCommandPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmGiftPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmGiftPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmImprovementRebuildPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmImprovementRebuildPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmPolicyBranchPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmPolicyBranchPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ConfirmWonderSitePopup (InGame)
**File:** UI/InGame/PopupsGeneric/ConfirmWonderSitePopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## DeclareWarMovePopup (InGame)
**File:** UI/InGame/PopupsGeneric/DeclareWarMovePopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## DeclareWarPlunderTradeRoutePopup (InGame)
**File:** UI/InGame/PopupsGeneric/DeclareWarPlunderTradeRoutePopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## DeclareWarRangeStrikePopup (InGame)
**File:** UI/InGame/PopupsGeneric/DeclareWarRangeStrikePopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## LiberateMinorPopup (InGame)
**File:** UI/InGame/PopupsGeneric/LiberateMinorPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## MinorCivEnterTerritoryPopup (InGame)
**File:** UI/InGame/PopupsGeneric/MinorCivEnterTerritoryPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## MinorCivGoldPopup (InGame)
**File:** UI/InGame/PopupsGeneric/MinorCivGoldPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## NetworkKickedPopup (InGame)
**File:** UI/InGame/PopupsGeneric/NetworkKickedPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GameplaySetActivePlayer.Add(HideWindow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## OutpostPopup (InGame)
**File:** UI/InGame/PopupsGeneric/OutpostPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GameplaySetActivePlayer.Add(HideWindow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## PuppetCityPopup (InGame)
**File:** UI/InGame/PopupsGeneric/PuppetCityPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventExitCityScreen.Add(CityScreenClosed)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ReturnCivilianPopup (InGame)
**File:** UI/InGame/PopupsGeneric/ReturnCivilianPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## StationPopup (InGame)
**File:** UI/InGame/PopupsGeneric/StationPopup.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.GameplaySetActivePlayer.Add(HideWindow)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("StationHelper")

---

## ResourceIconManager (InGame)
**File:** UI/InGame/ResourceIconManager.lua
**XML:** UI/InGame/ResourceIconManager.xml

### Controls
- ResourceIconContainer — Container
- ArtifactIconContainer — Container
- NestIconContainer — Container
- Anchor — WorldAnchor
- Icon — Image
- Anchor — WorldAnchor
- Icon — Image
- Anchor — WorldAnchor
- Icon — Image

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventRawResourceIconCreated.Add(OnResourceAdded)
- Events.SerialEventRawResourceIconDestroyed.Add(OnResourceRemoved)
- Events.SerialEventImprovementIconCreated.Add(OnImprovementAdded)
- Events.SerialEventImprovementIconDestroyed.Add(OnImprovementRemoved)
- Events.RequestYieldDisplay.Add(OnRequestYieldDisplay)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")
- include("ResourceTooltipGenerator")
- include("IconSupport")

---

## ResourceList (InGame)
**File:** UI/InGame/ResourceList.lua
**XML:** UI/InGame/ResourceList.xml

### Controls
- Root — Box
- ResourceStack — Stack
- ResourceQty — Label
- ResourceName — Label
- TradeInfoBox — Box
- TradeInfo — Label
- SortName — Button
- SortTradeInfo — Button
- ScrollPanel — ScrollPanel
- MainStack — Stack
- LuxuryHeader — Stack
- LuxuryToggle — Button
- LuxuryStack — Stack
- StrategicHeader — Stack
- StrategicToggle — Button
- StrategicStack — Stack
- BonusHeader — Stack
- BonusToggle — Button
- BonusStack — Stack
- ScrollBar — ScrollBar
- UpButton — UpButton
- DownButton — DownButton
- CloseButton — TextButton

### Click Handlers
- OnClose() → triggered by CloseButton
- OnLuxuryToggle() → triggered by LuxuryToggle
- OnStrategicToggle() → triggered by StrategicToggle
- OnBonusToggle() → triggered by BonusToggle
- OnSort() → triggered by SortName
- OnSort() → triggered by SortTradeInfo

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventGameDataDirty.Add(OnChangeEvent)
- Events.SerialEventCityInfoDirty.Add(OnChangeEvent)
- Events.GameplaySetActivePlayer.Add(OnChangeEvent)
- Events.OpenInfoCorner.Add(OnOpenInfoCorner)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")

---

## ResourceTooltipGenerator (InGame)
**File:** UI/InGame/ResourceTooltipGenerator.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## StationHelper (InGame)
**File:** UI/InGame/StationHelper.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("StringHelperInclude")

---

## StringHelperInclude (InGame)
**File:** UI/InGame/StringHelperInclude.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## TaskList (InGame)
**File:** UI/InGame/TaskList.lua
**XML:** UI/InGame/TaskList.xml

### Controls
- TaskLabel — Label
- TaskEntryImage — Image
- TaskListGrid — Grid
- GoalLabel — Label
- TaskStack — Stack

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.TaskListUpdate.Add(OnUpdate)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## TechPanel (InGame)
**File:** UI/InGame/TechPanel.lua
**XML:** UI/InGame/TechPanel.xml

### Controls
- ActiveStyle — GridButton
- B1_back — Button
- B1 — Button
- B2_back — Button
- B2 — Button
- B3_back — Button
- B3 — Button
- B4_back — Button
- B4 — Button
- B5_back — Button
- B5 — Button
- TechText — Label
- FinishedTechText — Label
- BigTechButton — Button
- TechIcon — Image
- TechProgressThisTurn — Image
- TechProgress — Image

### Click Handlers
- OpenTechTree() → triggered by ActiveStyle
- OpenTechTree() → triggered by BigTechButton
- OnTechnologyButtonRClicked() → triggered by BigTechButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventGameDataDirty.Add(OnTechPanelUpdated)
- Events.OpenInfoCorner.Add(OnOpenInfoCorner)
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.GameplaySetActivePlayer.Add(OnTechPanelActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")
- include("TechButtonInclude")
- include("TechHelpInclude")

---

## TechPopup (InGame)
**File:** UI/InGame/TechPopup.lua
**XML:** UI/InGame/TechPopup.xml

### Controls
- TechButtonContainer — Container
- TechButton — Button
- CurrentlyResearching — Grid
- CurrentlyResearchingTechName — Label
- CurrentlyResearchingTurns — Label
- Available — Grid
- AvailableTechName — Label
- AvailableTurns — Label
- FreeTech — Grid
- FreeTechName — Label
- FreeTurns — Label
- B1 — Button
- B2 — Button
- B3 — Button
- B4 — Button
- B5 — Button
- TechPortrait — Image
- TechQueue — Grid
- TechQueueLabel — Label
- ProgressMeter — Image
- ProgressMeterInternal — Meter
- AdvisorStack — Stack
- ScienceRecommendation — Image
- EconomicRecommendation — Image
- MilitaryRecommendation — Image
- GrowthRecommendation — Image
- CultureRecommendation — Image
- TechBackground — Box
- ScrollPanelBlackFrame — Box
- ScrollPanelFrame — Image
- OpenTTButton — GridButton
- ScrollPanel — ScrollPanel
- ButtonStack — Stack

### Click Handlers
- ClosePopup() → triggered by CloseButton
- OpenTechTree() → triggered by OpenTTButton
- TechSelected() → triggered by thisTechButtonInstance.TechButton
- GetTechPedia() → triggered by thisTechButtonInstance.TechButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventGameMessagePopup.Add(OnDisplay)
- Events.SerialEventGameDataDirty.Add(OnTechPanelUpdated)
- Events.GameplaySetActivePlayer.Add(OnTechPanelActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("TechButtonInclude")
- include("TechHelpInclude")

---

## TechButtonInclude (InGame)
**File:** UI/InGame/TechTree/TechButtonInclude.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- thisCallback() → triggered by thisTechButtonInstance[buttonName]
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton
- GetTechPedia() → triggered by thisButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InfoTooltipInclude")
- include("MathHelpers")

---

## TechFilterFunctions (InGame)
**File:** UI/InGame/TechTree/TechFilterFunctions.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## TechHelpInclude (InGame)
**File:** UI/InGame/TechTree/TechHelpInclude.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## TechMiniMap (InGame)
**File:** UI/InGame/TechTree/TechMiniMap.lua
**XML:** UI/InGame/TechTree/TechMiniMap.xml

### Controls
- TechTreeMiniMap — Button
- FadeAnimation — AlphaAnim
- Background — Grid
- TechTreeMiniMapCanvas — Box
- ClipRect — ScrollPanel
- VisibleArea — Grid
- DebugMarker — Box
- Node — Box
- NodeAnim — AlphaAnim
- NodeInner — Box

### Click Handlers
- OnClick() → triggered by TechTreeMiniMap
- OnForceReload() → triggered by TechTreeMiniMap

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- LuaEvents.TechWebMiniMapSetExtents.Add(OnSetExtents)
- LuaEvents.TechWebMiniMapDrawNodes.Add(OnDrawNodes)
- LuaEvents.TechWebMiniMapNewPosition.Add(OnTechWebMiniMapNewPosition)
- LuaEvents.TechWebMiniMapFadeOut.Add(OnFadeOut)
- LuaEvents.TechWebMiniMapFadeIn.Add(OnFadeIn)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## TechTree (InGame)
**File:** UI/InGame/TechTree/TechTree.lua
**XML:** UI/InGame/TechTree/TechTree.xml

### Controls
- BackgroundContainer — Container
- BackgroundImage — Image
- PanControl — SlideAnim
- ClickAfterDragBlocker — AlphaAnim
- FilteredDragPanel — DragPanel
- FilteredTechWall — Box
- TechTreeDragPanel — DragPanel
- CloseButton — GridButton
- FilterArea — Box
- FilterPulldown — PullDown
- Button — GridButton
- IconText — Label
- SearchArea — Grid
- SearchLabel — Label
- SearchEditBox — EditBox
- SearchResult1 — TextButton
- SearchResult2 — TextButton
- SearchResult3 — TextButton
- SearchResult4 — TextButton
- SearchResult5 — TextButton
- LoadingBarBacking — Box
- LoadingBar — Box
- TechButton — Button
- bg — Grid
- AdvisorStack — Stack
- Tear — Image
- NodeHolder — Image
- TechPortrait — Image
- AffinityRing — Image
- NodeName — TextButton
- TechQueueLabel — Label
- IconUnderlay1 — Image
- IconUnderlay2 — Image
- IconUnderlay3 — Image
- IconUnderlay4 — Image
- IconUnderlay5 — Image
- IconUnderlay6 — Image
- B1 — Button
- B2 — Button
- B3 — Button
- B4 — Button
- B5 — Button
- B6 — Button
- TechButton — Button
- spacer — Grid
- bg — Grid
- AdvisorStack — Stack
- Spacer — Box
- Tear — Image
- TechPortrait — Image
- AffinityRing — Image
- NodeName — TextButton
- TechQueueLabel — Label
- IconUnderlay1 — Image
- IconUnderlay2 — Image
- IconUnderlay3 — Image
- IconUnderlay4 — Image
- IconUnderlay5 — Image
- IconUnderlay6 — Image
- B1 — Button
- B2 — Button
- B3 — Button
- B4 — Button
- B5 — Button
- B6 — Button
- Accoutrements — Container
- LeafPieces — Container
- BorderLeaf — Image
- MeterLeaf — Box
- BgLeaf — Image
- NewAmountAnimLeaf — AlphaAnim
- NewAmountLeaf — Image
- AmountLeaf — Image
- FullPieces — Container
- BorderFull — Image
- MeterFull — Box
- BgFull — Image
- NewAmountAnimFull — AlphaAnim
- NewAmountFull — Image
- AmountFull — Image
- AdvisorMarking — Container
- AdvisorBackground — Image
- ScienceRecommendation — Image
- EconomicRecommendation — Image
- MilitaryRecommendation — Image
- GrowthRecommendation — Image
- CultureRecommendation — Image
- TechLine — Line
- Line — Line
- Sparkle — SlideAnim
- Content — AlphaAnim

### Click Handlers
- GetTechPedia() → triggered by thisTechButtonInstance.TechButton
- OnClickTech() → triggered by thisTechButtonInstance.TechButton
- OnClickTech() → triggered by thisTechButtonInstance.NodeName
- OnClose() → triggered by closes.
			thisTechButtonInstance.TechButton
- OnClose() → triggered by thisTechButtonInstance.NodeName
- OnClose() → triggered by CloseButton
- (anonymous function) → triggered by passed...
		controlTable.Button
- OnSearchResult1ButtonClicked() → triggered by SearchResult1
- OnSearchResult2ButtonClicked() → triggered by SearchResult2
- OnSearchResult3ButtonClicked() → triggered by SearchResult3
- OnSearchResult4ButtonClicked() → triggered by SearchResult4
- OnSearchResult5ButtonClicked() → triggered by SearchResult5

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.GameplaySetActivePlayer.Add(OnTechTreeActivePlayerChanged)
- Events.SerialEventResearchDirty.Add(OnEventResearchDirty)
- Events.SerialEventGameDataDirty.Add(OnEventGameDataDirty)
- Events.SerialEventGameMessagePopup.Add(OnDisplay)
- Events.TechAcquired.Add(OnTechAcquired)
- LuaEvents.TechTreePanToPercent.Add(OnPanToPercent)
- LuaEvents.LoadScreen_TechTreeGivenTimeSliceRemotely.Add(OnGivenTimeSliceRemotely)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("SupportFunctions")
- include("TechButtonInclude")
- include("TechHelpInclude")
- include("AffinityInclude")
- include("MathHelpers")
- include("TechFilterFunctions")

---

## TerrainPanel (InGame)
**File:** UI/InGame/TerrainPanel.lua
**XML:** UI/InGame/TerrainPanel.xml

### Controls
- TerrainPanel — Stack
- Exit_Button — Button
- ForceRefresh — Button
- RebuildIce — Button
- RebuildWaves — Button
- TerrainWireframe — CheckBox
- TerrainCacheTiles_Label — Label
- TerrainCachedMemoryUsage_Label — Label
- TerrainRenderedTiles_Label — Label
- GPUTerrainCreationTime_Label — Label
- CPUTerrainCreationTime_Label — Label

### Click Handlers
- ModeClicked() → triggered by Exit_Button
- ReloadIce() → triggered by RebuildIce

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## TopPanel (InGame)
**File:** UI/InGame/TopPanel.lua
**XML:** UI/InGame/TopPanel.xml

### Controls
- AffinityStack — Stack
- Harmony — GridButton
- HarmonyFullBar — Image
- HarmonyProgressBar — Image
- Purity — GridButton
- PurityFullBar — Image
- PurityProgressBar — Image
- Supremacy — GridButton
- SupremacyFullBar — Image
- SupremacyProgressBar — Image
- TopPanelInfoStack — Stack
- MenuButton — Button
- CivilopediaButton — Button
- CurrentTurn — Label
- SciencePerTurn — GridButton
- EnergyPerTurn — GridButton
- InternationalTradeRoutes — GridButton
- HealthString — GridButton
- CultureString — GridButton
- ResourceString — GridButton
- FaithString — GridButton
- UnitSupplyString — Image
- TopPanelMouseover — Grid
- TooltipLabel — Label

### Click Handlers
- OnCivilopedia() → triggered by CivilopediaButton
- OnMenu() → triggered by MenuButton
- OnAffinitiesClicked() → triggered by Affinities
- OnCultureClicked() → triggered by CultureString
- OnTechClicked() → triggered by SciencePerTurn
- OnFaithClicked() → triggered by FaithString
- OnGoldClicked() → triggered by EnergyPerTurn
- OnTradeRouteClicked() → triggered by InternationalTradeRoutes

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventGameDataDirty.Add(OnTopPanelDirty)
- Events.SerialEventTurnTimerDirty.Add(OnTopPanelDirty)
- Events.SerialEventCityInfoDirty.Add(OnTopPanelDirty)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("UIExtras")
- include("InfoTooltipInclude")

---

## TurnProcessing (InGame)
**File:** UI/InGame/TurnProcessing.lua
**XML:** UI/InGame/TurnProcessing.xml

### Controls
- Anim — AlphaAnim
- TurnProcessingGrid — Grid
- TurnProcessingTitle — Label
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.PlayerProcessingTurnStart.Add(OnAITurnStart)
- Events.ActivePlayerTurnStart.Add(OnPlayerTurnStart)
- Events.RemotePlayerTurnStart.Add(OnPlayerTurnStart)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("SupportFunctions")

---

## Tutorial (InGame)
**File:** UI/InGame/Tutorial.lua
**XML:** UI/InGame/Tutorial.xml

### Controls
- TutorialTextBox — Box
- TutorialText — Label

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("TutorialChecks")
- include("Tutorial_MainGame")
- include("Tutorial_1_MovementAndExploration")
- include("Tutorial_2_FoundCities")
- include("Tutorial_3_ImprovingCities")
- include("Tutorial_4_CombatAndConquest")
- include("Tutorial_5_Diplomacy")
- include("Tutorial_MainGame")
- include("TutorialEngine")

---

## UnitFlagManager (InGame)
**File:** UI/InGame/UnitFlagManager.lua
**XML:** UI/InGame/UnitFlagManager.xml

### Controls
- AirCraftFlags — Container
- CivilianFlags — Container
- MilitaryFlags — Container
- GarrisonFlags — Container
- OrbitalFlags — Container
- CityContainer — Container
- Anchor — WorldAnchor
- PullDown — PullDown
- MajorButton — Button
- Button — GridButton
- SelectAnim — AlphaAnim
- ButtonHL — Grid
- Count — Label
- PullDown — PullDown
- MajorButton — Button
- Button — GridButton
- SelectAnim — AlphaAnim
- ButtonHL — Grid
- Count — Label
- Anchor — WorldAnchor
- FlagShadow — Image
- AirAnchor — Container
- HealthBarBG — Image
- HealthBar — Bar
- FlagBaseOutline — Image
- FlagBase — Image
- NormalSelect — Image
- HealthBarSelect — Image
- Tier1 — Image
- Tier2 — Image
- Tier3 — Image
- NormalButton — Button
- NormalAlphaAnim — AlphaAnim
- NormalScrollAnim — ScrollAnim
- HealthBarButton — Button
- HealthBarAlphaAnim — AlphaAnim
- HealthBarScrollAnim — ScrollAnim
- LightEffect — Image
- UnitIconAnim — AlphaAnim
- UnitIconShadow — Image
- UnitIcon — Image

### Click Handlers
- UnitFlagClicked() → triggered by o.m_Instance.NormalButton
- UnitFlagEnter() → triggered by o.m_Instance.NormalButton
- UnitFlagExit() → triggered by o.m_Instance.NormalButton
- UnitFlagClicked() → triggered by o.m_Instance.HealthBarButton
- UnitFlagEnter() → triggered by o.m_Instance.HealthBarButton
- UnitFlagExit() → triggered by o.m_Instance.HealthBarButton
- (anonymous function) → triggered by o.m_Instance.NormalButton
- (anonymous function) → triggered by o.m_Instance.NormalButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventUnitCreated.Add(OnUnitCreated)
- Events.LocalMachineUnitPositionChanged.Add(OnUnitPositionChanged)
- Events.UnitActionChanged.Add(OnFlagTypeChange)
- Events.UnitGarrison.Add(OnFlagTypeChange)
- Events.UnitEmbark.Add(OnFlagTypeChange)
- Events.SerialEventUnitTeleportedToHex.Add(OnUnitTeleported)
- Events.UnitMoveQueueChanged.Add(OnUnitMoveQueueChanged)
- Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)
- Events.SerialEventCityCreated.Add(OnCityCreated)
- Events.UnitGarrison.Add(OnUnitGarrison)
- Events.UnitVisibilityChanged.Add(OnUnitVisibility)
- Events.SerialEventUnitDestroyed.Add(OnUnitDestroyed)
- Events.UnitSelectionChanged.Add(OnUnitSelect)
- Events.SerialEventUnitSetDamage.Add(OnUnitSetDamage)
- Events.UnitNameChanged.Add(OnUnitNameChanged)
- Events.MultiplayerGamePlayerUpdated.Add(UpdateAllFlagNames)
- Events.PlayerColorChanged.Add(OnPlayerColorChanged)
- Events.HexFOWStateChanged.Add(OnHexFogEvent)
- Events.UnitStateChangeDetected.Add(OnUnitFogEvent)
- Events.UnitShouldDimFlag.Add(OnDimEvent)
- Events.UnitMarkThreatening.Add(OnMarkThreateningEvent)
- Events.SerialEventCityDestroyed.Add(OnCityDestroyed)
- Events.SerialEventCityCaptured.Add(OnCityDestroyed)
- Events.RunCombatSim.Add(OnCombatBegin)
- Events.EndCombatSim.Add(OnCombatEnd)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- Events.SerialEventSetOrbitalView.Add(OnSetOrbitalView)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("SupportFunctions")
- include("IconSupport")
- include("InstanceManager")

---

## UnitList (InGame)
**File:** UI/InGame/UnitList.lua
**XML:** UI/InGame/UnitList.xml

### Controls
- Root — Box
- Button — Button
- SelectionFrame — Grid
- HealthBarBox — Box
- HealthBar — Bar
- UnitName — Label
- SelectAnim — AlphaAnim
- SelectHL — Grid
- UnitStack — Stack
- PromotionIndicator — AlphaAnim
- StatusBox — Box
- Status — Label
- MovementPip — Image
- SortName — Button
- SortStatus — Button
- SortMovement — Button
- MovementPip — Image
- ScrollPanel — ScrollPanel
- MainStack — Stack
- MilitaryStack — Stack
- CivilianSeperator — Image
- CivilianStack — Stack
- ScrollBar — ScrollBar
- UpButton — UpButton
- DownButton — DownButton
- OpenOverviewButton — Button
- CloseButton — TextButton

### Click Handlers
- OnClose() → triggered by CloseButton
- OpenOverview() → triggered by OpenOverviewButton
- UnitClicked() → triggered by instance.Button
- OnSort() → triggered by SortName
- OnSort() → triggered by SortStatus
- OnSort() → triggered by SortMovement

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventUnitDestroyed.Add(OnChangeEvent)
- Events.SerialEventUnitSetDamage.Add(OnChangeEvent)
- Events.UnitStateChangeDetected.Add(OnChangeEvent)
- Events.SerialEventUnitCreated.Add(OnChangeEvent)
- Events.UnitSelectionChanged.Add(OnChangeEvent)
- Events.UnitActionChanged.Add(OnChangeEvent)
- Events.UnitFlagUpdated.Add(OnChangeEvent)
- Events.UnitGarrison.Add(OnChangeEvent)
- Events.UnitEmbark.Add(OnChangeEvent)
- Events.SerialEventUnitMoveToHexes.Add(OnChangeEvent)
- Events.SerialEventUnitMove.Add(OnChangeEvent)
- Events.SerialEventUnitTeleportedToHex.Add(OnChangeEvent)
- Events.GameplaySetActivePlayer.Add(OnChangeEvent)
- Events.OpenInfoCorner.Add(OnOpenInfoCorner)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("InstanceManager")
- include("SupportFunctions")

---

## UnitMemberOverlay (InGame)
**File:** UI/InGame/UnitMemberOverlay.lua
**XML:** UI/InGame/UnitMemberOverlay.xml

### Controls
- CombatOverlays — Container
- Anchor — WorldAnchor
- InfoTxt1 — Label
- InfoTxt2 — Label
- TargetColor — Bar

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.UnitMemberOverlayAdd.Add(OnUnitOverlayAdd)
- Events.UnitMemberOverlayRemove.Add(OnUnitOverlayRemove)
- Events.UnitMemberOverlayShowHide.Add(OnUnitOverlayShowHide)
- Events.LocalMachineUnitPositionChanged.Add(OnUnitPositionChanged)
- Events.UnitMemberCombatTargetChanged.Add(OnUnitMemberCombatTargetChanged)
- Events.UnitMemberPositionChanged.Add(OnUnitMemberPositionChanged)
- Events.UnitMemberCombatStateChanged.Add(OnUnitMemberCombatStateChanged)
- Events.SerialEventUnitDestroyed.Add(OnUnitDestroyed)
- Events.UnitSelectionChanged.Add(OnUnitSelect)
- Events.HexFOWStateChanged.Add(OnHexFogEvent)
- Events.UnitStateChangeDetected.Add(OnUnitFogEvent)
- Events.UnitShouldDimFlag.Add(OnDimEvent)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("FLuaVector")
- include("InstanceManager")

---

## UnitUpgradeHelper (InGame)
**File:** UI/InGame/UnitUpgradeHelper.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- _(none detected)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(none detected)_

---

## ActionInfoPanel (InGame)
**File:** UI/InGame/WorldView/ActionInfoPanel.lua
**XML:** UI/InGame/WorldView/ActionInfoPanel.xml

### Controls
- EndTurnButton — GridButton
- EndTurnButtonProductionAlpha — AlphaAnim
- EndTurnButtonScienceAlpha — AlphaAnim
- EndTurnButtonVirtueAlpha — AlphaAnim
- EndTurnButtonFreeTechAlpha — AlphaAnim
- EndTurnButtonNextTurnAlpha — AlphaAnim
- EndTurnButtonPleaseWaitAlpha — AlphaAnim
- EndTurnButtonEndTurnAlpha — AlphaAnim
- EndTurnText — Label
- NextTurnBlocker — Box
- AdditionalToolTipHitArea — Container
- PleaseWait_Round — Button
- EndTurnButton_Round — Button
- UnitNeedsOrders_Round — Button
- NotificationPanel — LuaContext

### Click Handlers
- OnEndTurnClicked() → triggered by EndTurnButton
- OnEndTurnClicked() → triggered by PleaseWait_Round
- OnEndTurnClicked() → triggered by EndTurnButton_Round
- OnEndTurnClicked() → triggered by UnitNeedsOrders_Round
- OnEndTurnRightClicked() → triggered by EndTurnButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)
- Events.RemotePlayerTurnEnd.Add(OnRemotePlayerTurnEnd)
- Events.SerialEventEndTurnDirty.Add(OnEndTurnDirty)
- Events.EndTurnBlockingChanged.Add(OnEndTurnBlockingChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("FLuaVector")
- include("IconSupport")
- include("SupportFunctions")

---

## Advisors (InGame)
**File:** UI/InGame/WorldView/Advisors.lua
**XML:** UI/InGame/WorldView/Advisors.xml

### Controls
- AdvisorGrid — Grid
- ForeignRecommendation — FlipAnim
- EconomicRecommendation — FlipAnim
- MilitaryRecommendation — FlipAnim
- ScienceRecommendation — FlipAnim
- TutorialRecommendation — FlipAnim
- AdvisorStack — Stack
- AdvisorHeaderText — Label
- AdvisorBodyText — Label
- ShowMeButton — GridButton
- Question1String — Button
- Question2String — Button
- Question3String — Button
- Question4String — Button
- AdvisorDismissButton — GridButton
- AdvisorDismissLabel — Label
- ActivateButton — GridButton
- ActivateButtonText — Label

### Click Handlers
- OnAdvisorHelpClicked() → triggered by ActivateButton
- OnAdvisorDismissClicked() → triggered by AdvisorDismissButton
- OnQuestion1Clicked() → triggered by Question1String
- OnQuestion2Clicked() → triggered by Question2String
- OnQuestion3Clicked() → triggered by Question3String
- (anonymous function) → triggered by ShowMeButton
- (anonymous function) → triggered by AdvisorDismissButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.AdvisorDisplayShow.Add(OnAdvisorDisplayShow)
- Events.AdvisorDisplayHide.Add(OnClearAdvice)
- Events.SerialEventGameMessagePopupShown.Add(OnShowingAdvisorDetails)
- Events.SerialEventGameMessagePopupProcessed.Add(OnHidingAdvisorDetails)
- LuaEvents.AdvisorButtonEvent.Add(OnAdvisorButton)
- LuaEvents.GameMenuRaised.Add(OnGameMenuRaised)
- LuaEvents.GameMenuLowered.Add(OnGameMenuLowered)
- LuaEvents.CivilopediaShown.Add(OnCivilopediaShown)
- LuaEvents.CivilopediaHidden.Add(OnCivilopediaHidden)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- _(none detected)_

---

## DiploCorner (InGame)
**File:** UI/InGame/WorldView/DiploCorner.lua
**XML:** UI/InGame/WorldView/DiploCorner.xml

### Controls
- ChatPanel — Container
- InnerGridBG — Grid
- ChatScroll — ScrollPanel
- ChatStack — Stack
- ChatPull — PullDown
- LengthTest — Label
- ChatEntry — EditBox
- ChatToggle — Button
- ChatWaiting — AlphaAnim
- ChatToggleMouseOver — Image
- ChatToggleMouseOut — Image
- MPInvite — Button
- ActionCornerBackground — Image
- DiploStack — Stack
- DiploButton — Button
- DiploTail — Image
- UNTurnsLabel — Label
- VirtuesButton — Button
- VirtuesTail — Image
- EspionageButton — Button
- EspionageTail — Image
- UnassignedSpiesLabel — Label
- IntrigueWarning — AlphaAnim
- UnitUpgradeButton — Button
- UpgradeTail — Image
- QuestLogButton — Button
- QuestLogTail — Image
- OrbitalViewButton — Button
- OrbitalTail — Image
- MultiPull — PullDown
- Button — GridButton
- EndGameButton — Button
- Box — Box
- String — Label

### Click Handlers
- OnChatToggle() → triggered by ChatToggle
- OnMPInvite() → triggered by MPInvite
- OnVirtuesClicked() → triggered by VirtuesButton
- OnDiploClicked() → triggered by DiploButton
- OnUnitUpgradeButtonClicked() → triggered by UnitUpgradeButton
- OnClickOrbitalViewButton() → triggered by OrbitalViewButton
- OnQuestLogButtonClicked() → triggered by QuestLogButton
- OnEspionageButtonClicked() → triggered by EspionageButton
- OnEndGameButton() → triggered by EndGameButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.GameMessageChat.Add(OnChat)
- Events.MultiplayerGamePlayerDisconnected.Add(OnPlayerDisconnect)
- Events.SerialEventRealizeInGameMenu.Add(OnSubDiploPanelClosed)
- Events.SerialEventGameMessagePopup.Add(OnPopup)
- Events.SearchForPediaEntry.Add(function(args) Controls.MultiPull:ForceClose(); end)
- Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)
- Events.SerialEventSetOrbitalView.Add(OnSetOrbitalView)
- Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
- Events.OpenPlayerDealScreenEvent.Add(OnOpenPlayerDealScreen)
- Events.MultiplayerGamePlayerUpdated.Add(PopulateChatPull)
- Events.SerialEventGameDataDirty.Add(DoUpdateLeagueCountdown)
- Events.SerialEventEspionageScreenDirty.Add(DoUpdateEspionageButton)
- Events.NotificationAdded.Add(HandleNotificationAdded)
- Events.GameplaySetActivePlayer.Add(OnDiploCornerActivePlayerChanged)
- Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)
- Events.SerialEventEspionageScreenDirty.Add(OnSerialEventEspionageScreenDirty)
- LuaEvents.RequestRefreshAdditionalInformationDropdownEntries.Add(RefreshAdditionalInformationEntries)
- LuaEvents.AdditionalInformationDropdownSortEntries.Add(SortAdditionalInformationDropdownEntries)
- LuaEvents.SubDiploPanelClosed.Add(OnSubDiploPanelClosed)
- LuaEvents.UnitUpgradePopup_SubDiploPanelClosed.Add(OnSubDiploPanelClosed)
- LuaEvents.HideAllDiploPanels.Add(function() HideAllWindows(); end)
- LuaEvents.SubDiploPanelOpen.Add(OnSubDiploPanelOpen)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")
- include("GameplayUtilities")

---

## EnemyUnitPanel (InGame)
**File:** UI/InGame/WorldView/EnemyUnitPanel.lua
**XML:** UI/InGame/WorldView/EnemyUnitPanel.xml

### Controls
- Text — Label
- Value — Label
- Text — Label
- Value — Label
- AlphaIn — AlphaAnim
- DetailsGrid — Grid
- ShadowsLeft — Image
- ShadowsRight — Image
- MyCombatResultsStack — Stack
- MyDamage — Label
- MyDamageValue — Label
- MyStrength — Label
- MyStrengthValue — Label
- TheirCombatResultsStack — Stack
- TheirDamage — Label
- TheirDamageValue — Label
- TheirStrength — Label
- TheirStrengthValue — Label
- MyGreenBar — Image
- MyYellowBar — Image
- MyRedBar — Image
- MyDeltaBar — AlphaAnim
- MyDeltaBarFlash — Image
- TheirGreenBar — Image
- TheirYellowBar — Image
- TheirRedBar — Image
- TheirDeltaBar — AlphaAnim
- TheirDeltaBarFlash — Image
- GoodHeader — Grid
- GoodLabel — Label
- BadHeader — Grid
- BadLabel — Label
- MehHeader — Grid
- MehLabel — Label
- EnemyPanel — Grid
- UnitName — Label
- LongUnitName — Label
- ReallyLongUnitName — Label
- UnitMovementBox — Box
- UnitStatMovement — Label
- UnitStrengthBox — Box
- UnitStatStrength — Label
- UnitRangedAttackBox — Box
- UnitStatRangedAttack — Label
- RenderedEnemyPortrait — Button

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.WorldMouseOver.Add(OnWorldMouseOver)
- Events.SerialEventMouseOverHex.Add(OnMouseOverHex)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## MiniMapPanel (InGame)
**File:** UI/InGame/WorldView/MiniMapPanel.lua
**XML:** UI/InGame/WorldView/MiniMapPanel.xml

### Controls
- Item — Stack
- KeyColor — Box
- KeyName — Label
- MinimapHolder — Container
- OptionsPanel — Grid
- MainStack — Stack
- StrategicStack — Stack
- OverlayName — Label
- OverlayDropDown — PullDown
- IconName — Label
- IconDropDown — PullDown
- ShowFeatures — CheckBox
- ShowFogOfWar — CheckBox
- HideRecommendation — CheckBox
- ShowYield — CheckBox
- ShowResources — CheckBox
- ShowArtifacts — CheckBox
- ShowNests — CheckBox
- ShowGrid — CheckBox
- ShowTrade — CheckBox
- MinimapBacking — Box
- MinimapButton — Button
- MiniMapButtonOverImage — Grid
- MiniMapButtonOutImage — Grid
- Minimap — Button
- MinimapOverlapImage — Grid
- MapOptionsButton — Button
- StagingRoomButton — GridButton
- SimpleDiplo — LuaContext

### Click Handlers
- OnMinimapClick() → triggered by MinimapButton
- OnMapOptions() → triggered by MapOptionsButton
- OnStagingRoom() → triggered by StagingRoomButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.MinimapTextureBroadcastEvent.Add(OnMinimapInfo)
- Events.GameOptionsChanged.Add(UpdateOptionsPanel)
- Events.SerialEventHexGridOn.Add(OnGridOn)
- Events.SerialEventHexGridOff.Add(OnGridOff)
- Events.Event_ToggleTradeRouteDisplay.Add(OnShowTradeToggled)
- Events.RequestYieldDisplay.Add(OnYieldDisplay)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## MPList (InGame)
**File:** UI/InGame/WorldView/MPList.lua
**XML:** UI/InGame/WorldView/MPList.xml

### Controls
- MPListScroll — ScrollPanel
- MPListStack — Stack
- ScrollBar — ScrollBar
- Root — Stack
- TeamBox — Grid
- TeamName — Label
- Score — Label
- TeamClickEntry — BoxButton
- TeamStack — Stack
- TeamSeparator — Box
- Root — Grid
- ClickEntry — BoxButton
- PlayerDataStack — Stack
- LeftMarginBox — Box
- KickBox — Box
- KickButton — Button
- HostBox — Box
- HostIcon — Label
- ConnectedBox — Box
- ConnectionStatus — Image
- VoiceChatBox — Box
- VoiceChatIcon — Image
- DiploBox — Box
- DiploWaiting — Button
- IconBox — Box
- Icon — Image
- CivIconFrame — Container
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- NameBox — Box
- Name — Label
- ScoreBox — Box
- Score — Label
- PingBox — Box
- Ping — Label
- RightMarginBox — Box
- ConfirmKick — LuaContext

### Click Handlers
- MPListEntryClick() → triggered by controlTable.ClickEntry
- OnKickPlayer() → triggered by controlTable.KickButton
- OnDiploWaiting() → triggered by controlTable.DiploWaiting
- MPListEntryClick() → triggered by controlTable.ClickEntry
- OnKickPlayer() → triggered by controlTable.KickButton
- OnDiploWaiting() → triggered by controlTable.DiploWaiting
- MPListEntryClick() → triggered by teamEntry.TeamClickEntry

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.MultiplayerPingTimesChanged.Add(OnPingTimesChanged)
- Events.MultiplayerVoiceChatStart.Add(OnMultiplayerVoiceChatStart)
- Events.MultiplayerVoiceChatEnd.Add(OnMultiplayerVoiceChatEnd)
- Events.MultiplayerGamePlayerDisconnected.Add(UpdateAndSort)
- Events.MultiplayerGamePlayerUpdated.Add(UpdateAndSort)
- Events.MultiplayerHotJoinStarted.Add(UpdateAndSort)
- Events.MultiplayerHotJoinCompleted.Add(UpdateAndSort)
- Events.SerialEventCityInfoDirty.Add(RebuildDataIfChanged)
- Events.SerialEventScoreDirty.Add(OnScoreDirty)
- Events.RemotePlayerTurnStart.Add(OnRemotePlayerTurnStart)
- Events.RemotePlayerTurnEnd.Add(OnRemotePlayerTurnEnd)
- Events.ActivePlayerTurnStart.Add(OnLocalTurnStart)
- Events.SerialEventGameDataDirty.Add(OnSerialEventGameDataDirty)
- Events.GameOptionsChanged.Add(OnOptionsChanged)
- Events.GameplaySetActivePlayer.Add(OnMPListActivePlayerChanged)
- LuaEvents.ChatShow.Add(OnChatToggle)
- LuaEvents.ShowScoreList.Add(OnShowScoreList)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("SupportFunctions")
- include("InstanceManager")

---

## MPTurnPanel (InGame)
**File:** UI/InGame/WorldView/MPTurnPanel.lua
**XML:** UI/InGame/WorldView/MPTurnPanel.xml

### Controls
- Root — Container
- ActiveTurnAnim — AlphaAnim
- CivIconFrame — Box
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- MultiplayerStack — Stack
- TurnQueueGrid — Grid
- TurnQueueGridFrame — Grid
- TurnQueueStack — Stack
- TurnTimeRoot — Grid
- TimerCountDown — Label
- EndTurnTimerButton — Button
- EndTurnTimeMeter — Meter
- EndTurnTimeMeter_TurnEnded — Meter
- EndTurnTimerMyTurnAnim — AlphaAnim

### Click Handlers
- OnEndTurnTimerClicked() → triggered by EndTurnTimerButton

### Show/Hide
- ShowHide(isHide) registered on ContextPtr

### Events
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)
- Events.RemotePlayerTurnEnd.Add(OnRemotePlayerTurnEnd)
- Events.EndTurnTimerUpdate.Add(OnEndTurnTimerUpdate)
- Events.GameplaySetActivePlayer.Add(OnPlayerChangedEvent)
- Events.AIProcessingStartedForPlayer.Add(OnAITurnStart)
- Events.AIProcessingEndedForPlayer.Add(OnAITurnEnd)
- Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)
- Events.NewGameTurn.Add(UpdateTurnQueue)
- Events.SystemUpdateUI.Add(OnUpdateUI)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("TurnStatusBehavior")
- include("InstanceManager")

---

## NotificationPanel (InGame)
**File:** UI/InGame/WorldView/NotificationPanel.lua
**XML:** UI/InGame/WorldView/NotificationPanel.xml

### Controls
- ItemContainer — Button
- NotificationSlide — SlideAnim
- TimeOutAnim — AlphaAnim
- ItemButton — Button
- OverAnim — AlphaAnim
- ItemIcon — Image
- Multiplier — Label
- CivIcon2Frame — Container
- CivIcon2BG — Image
- CivIcon2 — Image
- CivIcon2Highlight — Image
- CivIconBounce — AlphaAnim
- CivIconFrame — Container
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- IconBounce — AlphaAnim
- ItemAnimIconBacking — Image
- ItemAnimIcon — Image
- BigItemContainer — Button
- NotificationSlide — SlideAnim
- TimeOutAnim — AlphaAnim
- BigItemButton — Button
- OverAnim — AlphaAnim
- Background — Image
- OutAnim — AlphaAnim
- BigItemIcon — Image
- Multiplier — Label
- ContainerStack — Stack
- TBNotificationStack — Stack
- NotificationScrollPanel — ScrollPanel
- ScrollBarBacking — Grid
- NotificationStack — Stack
- NotificationScrollBar — ScrollBar

### Click Handlers
- callbackFunction() → triggered by Controls[id]
- callbackFunction() → triggered by Controls[id]
- GenericLeftClick() → triggered by button
- GenericRightClick() → triggered by button
- GenericRightClick() → triggered by button

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.NotificationAdded.Add(OnNotificationAdded)
- Events.NotificationRemoved.Add(NotificationRemoved)
- Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")

---

## PathHelpManager (InGame)
**File:** UI/InGame/WorldView/PathHelpManager.lua
**XML:** UI/InGame/WorldView/PathHelpManager.xml

### Controls
- Anchor — WorldAnchor
- TurnLabel — Label
- Container — Container

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.UIPathFinderUpdate.Add(OnPath)
- Events.DisplayMovementIndicator.Add(OnDisplay)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("InstanceManager")

---

## PlotHelpText (InGame)
**File:** UI/InGame/WorldView/PlotHelpText.lua
**XML:** UI/InGame/WorldView/PlotHelpText.xml

### Controls
- TextBox — Grid
- Text — Label

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.SerialEventMouseOverHex.Add(OnMouseOverHex)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("PlotMouseoverInclude")

---

## SimpleDiploTrade (InGame)
**File:** UI/InGame/WorldView/SimpleDiploTrade.lua
**XML:** UI/InGame/WorldView/SimpleDiploTrade.xml

### Controls
- Button — GridButton
- Name — Label
- ButtonSize — Box
- CivIconFrame — Container
- CivIconBG — Image
- CivIcon — Image
- CivIconHighlight — Image
- Button — GridButton
- CityName — Label
- CityPop — Label
- Button — GridButton
- CityName — Label
- CityPop — Label
- Button — GridButton
- Button — GridButton
- ProposalLabel — Label
- VoteLabel — Label
- Container — Container
- Button — GridButton
- AmountEdit — EditBox
- DurationEdit — Label
- Container — Container
- Button — GridButton
- ProposalLabel — Label
- VoteLabel — Label
- DurationEdit — Label
- MainGrid — Grid
- CloseButton — Button
- TitleLabel — Label
- MainStack — Stack
- Pockets — Container
- UsPocketWhole — Grid
- UsPocketPanel — ScrollPanel
- UsPocketLeaderStack — Stack
- UsPocketLeaderClose — GridButton
- UsPocketCitiesStack — Stack
- UsPocketCitiesClose — GridButton
- UsPocketStack — Stack
- UsPocketFavors — GridButton
- UsPocketEnergy — GridButton
- UsPocketEnergyPerTurn — GridButton
- UsPocketResearchPerTurn — GridButton
- UsPocketStrategic — GridButton
- UsPocketStrategicStack — Stack
- UsPocketOpenBorders — GridButton
- UsPocketAlliance — GridButton
- UsPocketTradeAgreement — GridButton
- UsPocketCoopAgreement — GridButton
- UsPocketCities — GridButton
- UsPocketOtherPlayer — GridButton
- UsPocketOtherPlayerStack — Stack
- UsPocketOtherPlayerPeace — GridButton
- UsPocketOtherPlayerWar — GridButton
- ThemPocketWhole — Grid
- ThemPocketPanel — ScrollPanel
- ThemPocketLeaderStack — Stack
- ThemPocketLeaderClose — GridButton
- ThemPocketCitiesStack — Stack
- ThemPocketCitiesClose — GridButton
- ThemPocketStack — Stack
- ThemPocketFavors — GridButton
- ThemPocketEnergy — GridButton
- ThemPocketEnergyPerTurn — GridButton
- ThemPocketResearchPerTurn — GridButton
- ThemPocketStrategic — GridButton
- ThemPocketStrategicStack — Stack
- ThemPocketOpenBorders — GridButton
- ThemPocketAlliance — GridButton
- ThemPocketTradeAgreement — GridButton
- ThemPocketCoopAgreement — GridButton
- ThemPocketCities — GridButton
- ThemPocketOtherPlayer — GridButton
- ThemPocketOtherPlayerStack — Stack
- ThemPocketOtherPlayerPeace — GridButton
- ThemPocketOtherPlayerWar — GridButton
- Tables — Container
- UsTablePanel — ScrollPanel
- UsTableStack — Stack
- UsTablePeaceTreaty — GridButton
- UsTableFavors — GridButton
- UsFavorsFrame — Grid
- UsFavorsAmount — EditBox
- UsTableGold — GridButton
- UsGoldFrame — Grid
- UsGoldAmount — EditBox
- UsTableGoldPerTurn — Container
- UsTableGoldPerTurnButton — GridButton
- UsGoldPerTurnFrame — Grid
- UsGoldPerTurnAmount — EditBox
- UsGoldPerTurnTurns — Label
- UsTableResearchPerTurn — Container
- UsTableResearchPerTurnButton — GridButton
- UsResearchPerTurnFrame — Grid
- UsResearchPerTurnAmount — EditBox
- UsResearchPerTurnTurns — Label
- UsTableStrategicStack — Stack
- UsTableOpenBorders — GridButton
- UsTableOpenBordersDuration — Label
- UsTableAlliance — GridButton
- UsTableTradeAgreement — GridButton
- UsTableCoopAgreement — GridButton
- UsTableCitiesStack — Stack
- UsTableDeclareWarStack — Stack
- UsDeclareWarDuration — Label
- UsTableMakePeaceStack — Stack
- UsMakePeaceDuration — Label
- ThemTablePanel — ScrollPanel
- ThemTableStack — Stack
- ThemTablePeaceTreaty — GridButton
- ThemTableFavors — GridButton
- ThemFavorsFrame — Grid
- ThemFavorsAmount — EditBox
- ThemTableGold — GridButton
- ThemGoldFrame — Grid
- ThemGoldAmount — EditBox
- ThemTableGoldPerTurn — Container
- ThemTableGoldPerTurnButton — GridButton
- ThemGoldPerTurnFrame — Grid
- ThemGoldPerTurnAmount — EditBox
- ThemGoldPerTurnTurns — Label
- ThemTableResearchPerTurn — Container
- ThemTableResearchPerTurnButton — GridButton
- ThemTableResearchPerTurnFrame — Grid
- ThemResearchPerTurnAmount — EditBox
- ThemResearchPerTurnTurns — Label
- ThemTableStrategicStack — Stack
- ThemTableOpenBorders — GridButton
- ThemTableOpenBordersDuration — Label
- ThemTableAlliance — GridButton
- ThemTableTradeAgreement — GridButton
- ThemTableCoopAgreement — GridButton
- ThemTableCitiesStack — Stack
- ThemTableDeclareWarStack — Stack
- ThemDeclareWarDuration — Label
- ThemTableMakePeaceStack — Stack
- ThemMakePeaceDuration — Label
- ModificationBlock — Box
- ModifyButton — GridButton
- ProposeButton — GridButton
- CancelButton — GridButton
- UsCivIconFrame — Box
- UsCivIconBG — Image
- UsCivIcon — Image
- UsCivIconHighlight — Image
- UsText — Label
- ThemCivIconFrame — Box
- ThemCivIconBG — Image
- ThemCivIcon — Image
- ThemCivIconHighlight — Image
- ThemName — Label
- ThemCiv — Label

### Click Handlers
- OnModify() → triggered by ModifyButton
- OnBack() → triggered by CloseButton

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.OpenPlayerDealScreenEvent.Add(OnOpenPlayerDealScreen)
- Events.GameplaySetActivePlayer.Add(OnDiploActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("TradeLogic")

---

## TradeLogic (InGame)
**File:** UI/InGame/WorldView/TradeLogic.lua
**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_

### Controls
- _(no paired XML filename — control IDs unknown from this Lua file alone)_

### Click Handlers
- OnBack() → triggered by CancelButton
- SubStackHandler() → triggered by UsPocketOtherPlayer
- SubStackHandler() → triggered by ThemPocketOtherPlayer
- SubStackHandler() → triggered by UsPocketStrategic
- SubStackHandler() → triggered by ThemPocketStrategic
- OnPropose() → triggered by ProposeButton
- PocketDoFHandler() → triggered by UsPocketCoopAgreement
- PocketDoFHandler() → triggered by ThemPocketCoopAgreement
- TableDoFHandler() → triggered by UsTableCoopAgreement
- TableDoFHandler() → triggered by ThemTableCoopAgreement
- TableCityHandler() → triggered by instance.Button
- TableCityHandler() → triggered by instance.Button
- PocketFavorHandler() → triggered by UsPocketFavors
- PocketFavorHandler() → triggered by ThemPocketFavors
- TableFavorsHandler() → triggered by UsTableFavors
- TableFavorsHandler() → triggered by ThemTableFavors
- ChangeFavorsAmount() → triggered by UsFavorsAmount
- ChangeFavorsAmount() → triggered by ThemFavorsAmount
- PocketGoldHandler() → triggered by UsPocketEnergy
- PocketGoldHandler() → triggered by ThemPocketEnergy
- TableGoldHandler() → triggered by UsTableGold
- TableGoldHandler() → triggered by ThemTableGold
- ChangeGoldAmount() → triggered by UsGoldAmount
- ChangeGoldAmount() → triggered by ThemGoldAmount
- PocketGoldPerTurnHandler() → triggered by UsPocketEnergyPerTurn
- PocketGoldPerTurnHandler() → triggered by ThemPocketEnergyPerTurn
- TableGoldPerTurnHandler() → triggered by UsTableGoldPerTurnButton
- TableGoldPerTurnHandler() → triggered by ThemTableGoldPerTurnButton
- ChangeGoldPerTurnAmount() → triggered by UsGoldPerTurnAmount
- ChangeGoldPerTurnAmount() → triggered by ThemGoldPerTurnAmount
- PocketResearchPerTurnHandler() → triggered by UsPocketResearchPerTurn
- PocketResearchPerTurnHandler() → triggered by ThemPocketResearchPerTurn
- TableResearchPerTurnHandler() → triggered by UsTableResearchPerTurnButton
- TableResearchPerTurnHandler() → triggered by ThemTableResearchPerTurnButton
- ChangeResearchPerTurnAmount() → triggered by UsResearchPerTurnAmount
- ChangeResearchPerTurnAmount() → triggered by ThemResearchPerTurnAmount
- PocketOpenBordersHandler() → triggered by UsPocketOpenBorders
- PocketOpenBordersHandler() → triggered by ThemPocketOpenBorders
- TableOpenBordersHandler() → triggered by UsTableOpenBorders
- TableOpenBordersHandler() → triggered by ThemTableOpenBorders
- PocketAllianceHandler() → triggered by UsPocketAlliance
- PocketAllianceHandler() → triggered by ThemPocketAlliance
- TableAllianceHandler() → triggered by UsTableAlliance
- TableAllianceHandler() → triggered by ThemTableAlliance
- PocketTradeAgreementHandler() → triggered by UsPocketTradeAgreement
- PocketTradeAgreementHandler() → triggered by ThemPocketTradeAgreement
- TableTradeAgreementHandler() → triggered by UsTableTradeAgreement
- TableTradeAgreementHandler() → triggered by ThemTableTradeAgreement
- PocketResourceHandler() → triggered by controlTable.Button
- TableResourceHandler() → triggered by controlTable.Button
- ChangeResourceAmount() → triggered by controlTable.AmountEdit
- CityClose() → triggered by UsPocketCitiesClose
- CityClose() → triggered by ThemPocketCitiesClose
- OnChooseCity() → triggered by instance.Button
- ShowCityChooser() → triggered by UsPocketCities
- ShowCityChooser() → triggered by ThemPocketCities
- ShowOtherPlayerChooser() → triggered by UsPocketOtherPlayerWar
- ShowOtherPlayerChooser() → triggered by ThemPocketOtherPlayerWar
- ShowOtherPlayerChooser() → triggered by UsPocketOtherPlayerPeace
- ShowOtherPlayerChooser() → triggered by ThemPocketOtherPlayerPeace
- LeaderClose() → triggered by UsPocketLeaderClose
- LeaderClose() → triggered by ThemPocketLeaderClose
- LeaderSelected() → triggered by controlTable.Button
- LeaderSelected() → triggered by controlTable.Button
- OnOtherPlayerTablePeace() → triggered by controlTable.Button
- OnOtherPlayerTableWar() → triggered by controlTable.Button
- OnOtherPlayerTablePeace() → triggered by controlTable.Button
- OnOtherPlayerTableWar() → triggered by controlTable.Button

### Show/Hide
- OnShowHide(isHide) registered on ContextPtr

### Events
- Events.AILeaderMessage.Add(LeaderMessageHandler)
- Events.ClearDiplomacyTradeTable.Add(DoClearDeal)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("SupportFunctions")
- include("InfoTooltipInclude")

---

## UnitPanel (InGame)
**File:** UI/InGame/WorldView/UnitPanel.lua
**XML:** UI/InGame/WorldView/UnitPanel.xml

### Controls
- PlotButtonContainer — Container
- UnitActionButton — GridButton
- UnitActionIcon — Image
- UnitPromotionImage — Image
- Base — Box
- UnitPanelBackground — Grid
- StatStack — Stack
- UnitNameButton — Button
- UnitName — Label
- XPFrame — Grid
- XPMeter — TextureBar
- CycleLeft — Button
- CycleRight — Button
- EarnedPromotionStack — Stack
- UnitMovementBox — Box
- UnitStatMovement — TextButton
- UnitStatusInfoImage — Image
- UnitStatusInfo — Label
- UnitStrengthBox — Grid
- UnitStatStrength — TextButton
- UnitRangedAttackBox — Grid
- UnitStatRangedAttack — TextButton
- UnitStatNameRangedAttack — TextButton
- WorkerProgressLabel — Label
- WorkerProgressIconFrame — Image
- WorkerProgressFrame — Box
- WorkerProgressBar — TextureBar
- WorkerProgressIcon — Image
- ActionRowSlider — AlphaAnim
- AllActions — Box
- BuildStack — Stack
- ContainerStack — Stack
- PrimaryStack — Stack
- BuildCityButton — GridButton
- BuildCityIcon — Image
- SecondaryStack — Stack
- BuildPanel — Grid
- BuildHeader — Grid
- BuildLabel — Label
- PromotionText — Label
- WorkerActionPanel — Stack
- RecommendedActionButton — GridButton
- RecommendedActionLabel — Label
- RecommendedActionImage — Image
- RenderedUnitPortrait — Button
- UnitTypeFrame — Image
- UnitIconBackground — Image
- UnitIconShadow — Image
- UnitIcon — Image
- UnitActionMouseover — Grid
- UnitActionHotKey — Label
- UnitActionText — Label
- UnitActionHelp — Label
- HealthBar — Image
- GreenBar — Image
- YellowBar — Image
- RedBar — Image
- UpgradePerkIcon1 — Image
- UpgradePerkIcon2 — Image
- UpgradePerkIcon3 — Image
- UpgradePerkIcon4 — Image

### Click Handlers
- OnUnitActionClicked() → triggered by RecommendedActionButton
- OnUnitActionClicked() → triggered by instance.UnitActionButton
- OnLandmarkActionClicked() → triggered by instance.UnitActionButton
- OnLandmarkActionClicked() → triggered by instance.UnitActionButton
- OnCycleLeftClicked() → triggered by CycleLeft
- OnCycleRightClicked() → triggered by CycleRight
- OnUnitNameClicked() → triggered by UnitNameButton
- OnRenderedUnitPortraitClicked() → triggered by RenderedUnitPortrait
- OnUnitRClicked() → triggered by UnitPortraitButton

### Show/Hide
- ShowHideHandler(isHide) registered on ContextPtr

### Events
- Events.SerialEventUnitInfoDirty.Add(OnInfoPaneDirty)
- Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)
- Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)
- LuaEvents.EnemyPanelHide.Add(OnEnemyPanelHide)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("IconSupport")
- include("InstanceManager")
- include("InfoTooltipInclude")

---

## WorldView (InGame)
**File:** UI/InGame/WorldView/WorldView.lua
**XML:** UI/InGame/WorldView/WorldView.xml

### Controls
- PathHelpManager — LuaContext
- NewTurn — LuaContext
- TurnProcessing — LuaContext
- PlotHelpText — LuaContext
- MPTurnPanel — LuaContext
- UnitPanel — LuaContext
- EnemyUnitPanel — LuaContext
- MPList — LuaContext
- UnitMemberOverlay — LuaContext
- InfoCorner — LuaContext
- TestAnim — SlideAnim
- DiploCorner — LuaContext
- ActionInfoPanel — LuaContext
- MiniMapPanel — LuaContext
- ForeignPanel — LuaContext
- TaskList — LuaContext
- Tutorial — LuaContext

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.KeyUpEvent.Add(KeyUpHandler)
- Events.UIPathFinderUpdate.Add(OnUIPathFinderUpdate)
- Events.SerialEventMouseOverHex.Add(OnMouseMoveHex)
- Events.ClearUnitMoveHexRange.Add(OnClearUnitMoveHexRange)
- Events.StartUnitMoveHexRange.Add(OnStartUnitMoveHexRange)
- Events.AddUnitMoveHexRangeHex.Add(OnAddUnitMoveHexRangeHex)
- Events.EndUnitMoveHexRange.Add(OnEndUnitMoveHexRange)
- Events.MultiplayerGameAbandoned.Add(OnMultiplayerGameAbandoned)
- Events.MultiplayerGameLastPlayer.Add(OnMultiplayerGameLastPlayer)
- Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — yes

### Includes
- include("FLuaVector")
- include("Planetfall")
- include("GameplayUtilities")

---

## YieldIconManager (InGame)
**File:** UI/InGame/YieldIconManager.lua
**XML:** UI/InGame/YieldIconManager.xml

### Controls
- Image — Image
- Text — Label
- Anchor — WorldAnchor
- Stack — Stack
- CultureContainer — Container
- Scrap — Container
- YieldStore — Container

### Click Handlers
- _(no `:RegisterCallback(` matches)_

### Show/Hide
- _(no `ContextPtr:SetShowHideHandler` registration)_

### Events
- Events.ShowHexYield.Add(ShowHexYield)
- Events.HexYieldMightHaveChanged.Add(OnYieldChangeEvent)
- Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged)

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- include("FLuaVector")
- include("InstanceManager")

---

## CityStateGreetingPopupOpenCenter (InGame)
**File:** none (no `*.lua` with same basename beside this XML)
**XML:** UI/InGame/Popups/CityStateGreetingPopupOpenCenter.xml

### Controls
- TitleLabel — Label
- EraImage — Image
- DescriptionLabel — Label
- CloseButton — GridButton
- TechIconFrame — Image

### Click Handlers
- _(no paired `.lua`; handlers live in another screen’s Lua)_

### Show/Hide
- _(no paired `.lua`)_

### Events
- _(no paired `.lua`)_

### Input
- ContextPtr:SetInputHandler(fn) — no

### Includes
- _(no paired `.lua`)_

---


# Missing folder: UI/Shared (not found)

