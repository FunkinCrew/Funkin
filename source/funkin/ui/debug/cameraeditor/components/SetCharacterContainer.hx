package funkin.ui.debug.cameraeditor.components;

#if FEATURE_CAMERA_EDITOR
import funkin.play.event.SetCharacterSongEvent;
import funkin.ui.haxeui.components.CharacterPickerButton;
import funkin.ui.haxeui.components.LabeledRow;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.events.UIEvent;

/**
 * The contents of the Properties panel, while a Change Character event is selected.
 */
class SetCharacterContainer extends BaseEventContainer
{
  static final SLOTS:Array<
    {id:Int, text:String}> = [
    {
      id: 0,
      text: 'Player'
    },
    {
      id: 1,
      text: 'Opponent'
    },
    {
      id: 2,
      text: 'Girlfriend'
    }
  ];

  var targetDropdown:DropDown;
  var characterPicker:CharacterPickerButton;
  var continueSingCheck:CheckBox;
  var moveCameraCheck:CheckBox;
  var copyOffsetCheck:CheckBox;

  public function new(state:CameraEditorState)
  {
    super(state);
    this.id = 'propertiesContainer';
    this.percentWidth = 100;

    targetDropdown = new DropDown();
    targetDropdown.width = 160;
    for (slot in SLOTS) targetDropdown.dataSource.add({
      id: Std.string(slot.id),
      text: slot.text
    });
    addRow('Target', targetDropdown);

    characterPicker = new CharacterPickerButton();
    characterPicker.width = 160;
    addRow('Character', characterPicker);

    continueSingCheck = addCheck('Continue Sing Animation', 'continueSing');
    moveCameraCheck = addCheck('Move Camera To New Character', 'moveCamera');
    copyOffsetCheck = addCheck('Copy Script Position Offset', 'copyOffset');

    targetDropdown.registerEvent(UIEvent.CHANGE, onChange_target);
    characterPicker.registerEvent(UIEvent.CHANGE, onChange_character);
  }

  function addRow(label:String, control:haxe.ui.core.Component):Void
  {
    var row:LabeledRow = new LabeledRow();
    row.text = label;
    row.addComponent(control);
    addComponent(row);
  }

  function addCheck(label:String, fieldName:String):CheckBox
  {
    var check:CheckBox = new CheckBox();
    check.text = label;
    addComponent(check);
    bindBoolField(check, fieldName);
    return check;
  }

  public function loadCurrentEventData():Void
  {
    var primary = primaryEvent;
    if (primary == null) return;

    markShared(targetDropdown, allMatch('char', SetCharacterSongEvent.DEFAULT_CHAR));
    var target:Int = slotToInt(SetCharacterSongEvent.resolveSlot(primary.value?.char));
    quietly(targetDropdown, () -> targetDropdown.selectItemBy(item -> item != null && Std.parseInt(item.id) == target));
    rememberChoice(targetDropdown, target);

    var sameCharacter:Bool = allMatch('id', SetCharacterSongEvent.DEFAULT_ID);
    markShared(characterPicker, sameCharacter);
    characterPicker.characterId = primary.getString('id') ?? SetCharacterSongEvent.DEFAULT_ID;
    if (!sameCharacter) characterPicker.showMixed();

    loadBoolField(continueSingCheck, 'continueSing', SetCharacterSongEvent.DEFAULT_CONTINUE_SING);
    loadBoolField(moveCameraCheck, 'moveCamera', SetCharacterSongEvent.DEFAULT_MOVE_CAMERA);
    loadBoolField(copyOffsetCheck, 'copyOffset', SetCharacterSongEvent.DEFAULT_COPY_OFFSET);

    updateCameraPreview();
  }

  function onChange_target(_):Void
  {
    if (primaryEvent == null || targetDropdown.disabled || targetDropdown.selectedItem == null) return;

    var value:Int = Std.parseInt(targetDropdown.selectedItem.id);
    if (!isUserChoiceChange(targetDropdown, value)) return;

    setOnAll('char', value);
    updateCameraPreview();
  }

  function onChange_character(_):Void
  {
    if (primaryEvent == null || characterPicker.disabled || characterPicker.characterId == '') return;

    setOnAll('id', characterPicker.characterId);
    markShared(characterPicker, true);
    updateCameraPreview();
  }

  static function slotToInt(slot:Null<funkin.play.character.BaseCharacter.CharacterType>):Int
  {
    return switch (slot)
    {
      case BF:
        0;
      case GF:
        2;
      default:
        1;
    }
  }
}
#end
