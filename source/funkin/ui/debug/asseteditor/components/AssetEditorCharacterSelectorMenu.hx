package funkin.ui.debug.asseteditor.components;

#if (FEATURE_ASSET_EDITOR || FEATURE_CHART_EDITOR || FEATURE_CAMERA_EDITOR)
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.util.SortUtil;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.containers.Grid;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.menus.Menu;
import haxe.ui.core.Screen;
import haxe.ui.events.UIEvent;

/**
 * A menu for picking a character by their icon.
 */
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/chart-editor/dialogs/character-icon-selector.xml'))
class AssetEditorCharacterSelectorMenu extends Menu
{
  /**
   * How close the menu can get to the edge of the screen, in pixels.
   */
  static final SCREEN_MARGIN:Float = 8;

  public var charSelectScroll:ScrollView;
  public var charIconName:Label;
  public var charVariationDropdown:DropDown;

  var currentCharId:String = '';
  var currentBaseCharId:String = '';
  var currentCharButton:Null<Button> = null;
  var isUpdatingVariationDropdown:Bool = false;
  var fadeTween:Null<FlxTween> = null;

  /**
   * Called with the ID of the picked character, or an empty string for none.
   */
  var onSelect:String->Void;

  /**
   * The last picked variation of each base character.
   */
  final lastSelectedVariations:Map<String, String> = [];

  function new(charId:String, onSelect:String->Void)
  {
    super();

    this.onSelect = onSelect;
    currentCharId = charId;
    currentBaseCharId = charId == '' ? '' : (CharacterRegistry.instance.getBaseCharacterId(charId) ?? charId);
    if (currentBaseCharId != '' && currentCharId != '') lastSelectedVariations.set(currentBaseCharId, currentCharId);

    buildCharacterGrid();
    buildVariationDropdown();
    charIconName.text = getCharacterDisplayText(currentCharId);

    registerEvent(UIEvent.CLOSE, _ -> disposeComponent());
  }

  /**
   * Open the menu at the mouse, and focus the picked character's button.
   */
  function showAtMouse():Void
  {
    var screen:Screen = Screen.instance;
    this.x = Math.max(SCREEN_MARGIN, Math.min(screen.currentMouseX, screen.width - this.width - SCREEN_MARGIN));
    this.y = Math.max(SCREEN_MARGIN, Math.min(screen.currentMouseY, screen.height - this.height - SCREEN_MARGIN));

    this.alpha = 0;
    this.y -= 10;
    fadeTween = FlxTween.tween(this, {
      alpha: 1,
      y: this.y + 10
    }, 0.2, {
      ease: FlxEase.quartOut,
      onComplete: function(_)
      {
        if (currentCharButton != null) currentCharButton.focus = true;
      }
    });
  }

  function buildCharacterGrid():Void
  {
    var charGrid:Grid = new Grid();
    charGrid.columns = 5;
    charGrid.width = charSelectScroll.width;
    charSelectScroll.addComponent(charGrid);

    var characterIds:Array<String> = CharacterRegistry.instance.listBaseCharacterIds();
    characterIds.sort(SortUtil.alphabetically);
    characterIds.insert(0, ''); // An empty ID is none.

    for (charIndex => charId in characterIds)
    {
      var charData:Null<CharacterData> = charId == '' ? null : CharacterRegistry.instance.fetchCharacterData(charId);
      if (charId != '' && charData == null) continue;

      var charButton:Button = new Button();
      charButton.width = 70;
      charButton.height = 70;
      charButton.padding = 8;
      charButton.iconPosition = 'top';

      if (charId == currentBaseCharId)
      {
        charSelectScroll.vscrollPos = Math.floor(charIndex / charGrid.columns) * 80;
        currentCharButton = charButton;
      }

      var pixelIcon = charId == '' ? null : CharacterRegistry.getCharPixelIconAsset(charId);
      charButton.icon = pixelIcon != null ? haxe.ui.util.Variant.fromImageData(pixelIcon) : null;
      charButton.text = charData == null ? 'None' : shortenCharacterName(charData.name);

      charButton.onClick = _ -> selectBaseCharacter(charId);
      charButton.onMouseOver = _ -> charIconName.text = getCharacterDisplayText(getPreviewCharacterId(charId));
      charButton.onMouseOut = _ -> charIconName.text = getCharacterDisplayText(currentCharId);

      charGrid.addComponent(charButton);
    }
  }

  function buildVariationDropdown():Void
  {
    charVariationDropdown.onChange = function(_)
    {
      if (isUpdatingVariationDropdown || charVariationDropdown.selectedItem == null) return;

      var selectedId:String = charVariationDropdown.selectedItem.id;
      if (selectedId == currentCharId) return;

      currentCharId = selectedId;
      if (currentBaseCharId != '') lastSelectedVariations.set(currentBaseCharId, currentCharId);

      onSelect(currentCharId);
      charIconName.text = getCharacterDisplayText(currentCharId);
    };

    populateVariationDropdown(currentBaseCharId, currentCharId);
  }

  function populateVariationDropdown(baseId:String, selectedId:String):Void
  {
    isUpdatingVariationDropdown = true;
    charVariationDropdown.dataSource.clear();

    if (baseId == '')
    {
      var noneItem = {id: '', text: 'None'};
      charVariationDropdown.dataSource.add(noneItem);
      charVariationDropdown.selectedItem = noneItem;
      charVariationDropdown.disabled = true;
      isUpdatingVariationDropdown = false;
      return;
    }

    var variations = CharacterRegistry.instance.getCharacterVariations(baseId);
    var selectedItem:Null<Dynamic> = null;
    for (variation in variations)
    {
      var item = {id: variation.id, text: variation.name};
      charVariationDropdown.dataSource.add(item);
      if (variation.id == selectedId) selectedItem = item;
    }

    if (selectedItem == null && variations.length > 0)
    {
      selectedItem = {id: variations[0].id, text: variations[0].name};
    }

    charVariationDropdown.disabled = variations.length <= 1;
    if (selectedItem != null) charVariationDropdown.selectedItem = selectedItem;

    isUpdatingVariationDropdown = false;
  }

  function selectBaseCharacter(baseId:String):Void
  {
    currentBaseCharId = baseId;
    currentCharId = getPreviewCharacterId(baseId);

    populateVariationDropdown(baseId, currentCharId);
    onSelect(currentCharId);
    charIconName.text = getCharacterDisplayText(currentCharId);
  }

  /**
   * The variation last picked for a base character, or the base character itself.
   */
  function getPreviewCharacterId(baseId:String):String
  {
    if (baseId == '') return '';

    var rememberedId:Null<String> = lastSelectedVariations.get(baseId);
    if (rememberedId != null)
    {
      for (variation in CharacterRegistry.instance.getCharacterVariations(baseId))
      {
        if (variation.id == rememberedId) return rememberedId;
      }
    }
    return baseId;
  }

  static function getCharacterDisplayText(charId:String):String
  {
    if (charId == '') return 'None';
    var charData:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    return '${charData?.name ?? charId} [${charId}]';
  }

  static function shortenCharacterName(name:String, maxLength:Int = 7):String
  {
    return name.length <= maxLength ? name : '${name.substr(0, maxLength - 1)}…';
  }

  override function onDestroy():Void
  {
    fadeTween?.cancel();
    super.onDestroy();
  }

  /**
   * Open the menu at the mouse.
   * @param charId The character picked when it opens, or an empty string for none.
   * @param onSelect Called with the ID of each character picked, or an empty string for none.
   */
  public static function build(charId:String, onSelect:String->Void):AssetEditorCharacterSelectorMenu
  {
    var menu:AssetEditorCharacterSelectorMenu = new AssetEditorCharacterSelectorMenu(charId, onSelect);
    Screen.instance.addComponent(menu);
    menu.validateNow();
    menu.showAtMouse();
    return menu;
  }
}
#end
