package funkin.ui.haxeui.components;

#if (FEATURE_CHART_EDITOR || FEATURE_CAMERA_EDITOR)
import funkin.data.character.CharacterRegistry;
import funkin.ui.debug.asseteditor.components.AssetEditorCharacterSelectorMenu;
import haxe.ui.components.Button;
import haxe.ui.events.UIEvent;

class CharacterPickerButton extends Button
{
  public static final MIXED_TEXT:String = 'Mixed';

  public var characterId(default, set):String = '';

  public function new()
  {
    super();
    this.iconPosition = 'left';
    this.onClick = _ -> openMenu();
    refreshLabel();
  }

  function set_characterId(value:Null<String>):String
  {
    characterId = value ?? '';
    refreshLabel();
    return characterId;
  }

  /**
   * Shows that the selected events have different characters.
   */
  public function showMixed():Void
  {
    this.icon = null;
    this.text = MIXED_TEXT;
  }

  public function refreshLabel():Void
  {
    var name:Null<String> = characterId == '' ? null : CharacterRegistry.instance.fetchCharacterData(characterId)?.name;
    var pixelIcon = name != null ? CharacterRegistry.getCharPixelIconAsset(characterId) : null;
    this.icon = pixelIcon != null ? haxe.ui.util.Variant.fromImageData(pixelIcon) : null;
    this.text = name != null ? '${name} (${characterId})' : characterId;
  }

  function openMenu():Void
  {
    if (this.disabled) return;

    AssetEditorCharacterSelectorMenu.build(characterId, function(newId:String):Void
    {
      if (newId == '' || newId == characterId) return;
      characterId = newId;
      dispatch(new UIEvent(UIEvent.CHANGE));
    }).zIndex = 1000;
  }
}
#end
