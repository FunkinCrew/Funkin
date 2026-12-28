package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorSaveHandler;
import funkin.util.FileUtil;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import funkin.ui.debug.asseteditor.commands.CreateVariationCommand;
import haxe.ui.containers.Frame;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.events.FocusEvent;
import haxe.ui.events.KeyboardEvent;

/**
 * The dialog for creating a new character.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.macros.ComponentMacros.build('assets/exclude/ui/editors/asset-editor/dialogs/new-character.xml'))
class AssetEditorNewCharacterDialog extends Dialog
{
  static final STATUS_OK_STYLE:String = 'color: #66CC66;';
  static final STATUS_ERROR_STYLE:String = 'color: #E06060;';
  static final STATUS_DIM_STYLE:String = 'color: #888888;';

  /**
   * Character IDs can only use these characters.
   */
  static final VALID_ID:EReg = ~/^[a-z0-9_-]+$/;

  var newCharacterPath:TextField;
  var newCharacterBrowseFolder:Button;
  var newCharacterBrowseXml:Button;
  var newCharacterStatus:Label;
  var newCharacterId:TextField;
  var newCharacterName:TextField;
  var newCharacterAnimations:VBox;
  var newCharacterExtraTextures:VBox;
  var newCharacterExtraStatus:Label;
  var newCharacterAddFolder:Button;
  var newCharacterAddXml:Button;
  var newCharacterError:Label;
  var newCharacterCancel:Button;
  var newCharacterCreate:Button;
  var newCharacterVariationOf:Button;
  var newCharacterVariationNameRow:HBox;
  var newCharacterVariationName:TextField;
  var newCharacterVariationNote:Label;
  var newCharacterExtraFrame:Frame;
  var newCharacterAnimationsFrame:Frame;
  var assetEditorState:AssetEditorState;

  /**
   * The character this is a variation of, or `null` for none.
   */
  var variationParentId:Null<String> = null;

  /**
   * The loaded texture.
   */
  var texture:Null<AssetEditorCharacterTexture> = null;

  /**
   * The path the texture was last loaded from.
   */
  var loadedPath:Null<String> = null;

  /**
   * The character's other textures.
   */
  var extraTextures:Array<AssetEditorCharacterTexture> = [];

  /**
   * Each detected animation, and the index of its texture. 0 is the main texture.
   */
  var animationRows:Array<{checkbox:CheckBox, nameField:TextField, prefix:String, animType:String, texture:Int}> = [];

  public function new(assetEditorState:AssetEditorState)
  {
    super();

    this.assetEditorState = assetEditorState;

    newCharacterPath.registerEvent(KeyboardEvent.KEY_DOWN, function(event:KeyboardEvent)
    {
      if (event.keyCode == flixel.input.keyboard.FlxKey.ENTER) loadTexture();
    });
    newCharacterPath.registerEvent(FocusEvent.FOCUS_OUT, _ -> loadTexture());

    var browsed:String->Void = function(path:String)
    {
      newCharacterPath.text = path;
      loadTexture();
    };
    newCharacterBrowseFolder.onClick = _ -> FileUtil.browseForDirectory('Choose a Texture Atlas Folder', browsed);
    newCharacterBrowseXml.onClick = _ -> FileUtil.browseForFile('Choose a Spritesheet XML', [FileUtil.FILE_FILTER_XML], file -> browsed(file.fullPath ?? ''));

    newCharacterAddFolder.onClick = _ -> FileUtil.browseForDirectory('Add a Texture Atlas Folder', addExtraTexture);
    newCharacterAddXml.onClick = _ -> FileUtil.browseForFile('Add a Spritesheet XML', [FileUtil.FILE_FILTER_XML], file -> addExtraTexture(file.fullPath ?? ''));

    newCharacterId.onChange = _ -> validate();
    newCharacterName.onChange = _ -> validate();
    newCharacterVariationOf.onClick = _ -> AssetEditorCharacterSelectorMenu.build(variationParentId ?? '', setVariationParent);

    newCharacterCancel.onClick = _ -> hideDialog(DialogButton.CANCEL);
    newCharacterCreate.onClick = _ -> createCharacter();

    validate();
  }

  /**
   * Make the new character a variation of another, or a character of its own.
   * @param parentId The character to copy, or an empty string for none.
   */
  function setVariationParent(parentId:String):Void
  {
    var parentData:Null<CharacterData> = parentId.length > 0 ? CharacterRegistry.instance.fetchCharacterData(parentId) : null;
    variationParentId = parentData != null ? parentId : null;
    var isVariation:Bool = parentData != null;

    newCharacterVariationOf.text = parentData != null ? '${parentData.name} ($parentId)' : 'None';
    newCharacterVariationNameRow.hidden = !isVariation;
    newCharacterExtraFrame.hidden = isVariation;
    newCharacterAnimationsFrame.hidden = isVariation;
    newCharacterVariationNote.hidden = !isVariation;

    if (parentData != null)
    {
      newCharacterVariationNote.text = 'Data and animations copied from ${parentData.name}.\n';
      var baseId:String = CharacterRegistry.instance.getBaseCharacterId(parentId) ?? parentId;
      if (trimmed(newCharacterId).length == 0) newCharacterId.text = '$baseId-variation';
      if (trimmed(newCharacterName).length == 0) newCharacterName.text = parentData.name;
      if (texture == null) setStatus('Optional for a variation.', STATUS_DIM_STYLE);
    }
    else if (texture == null)
      setStatus('Choose a texture to start.', STATUS_DIM_STYLE);

    validate();
  }

  /**
   * Load the texture at the path, then find its animations.
   */
  function loadTexture():Void
  {
    var path:String = trimmed(newCharacterPath);
    if (path == loadedPath) return;
    loadedPath = path;

    texture = null;
    clearAnimations();

    if (path.length == 0)
    {
      setStatus('Choose a texture to start.', STATUS_DIM_STYLE);
      validate();
      return;
    }

    var result = AssetEditorCharacterTexture.load(path);
    var loaded:Null<AssetEditorCharacterTexture> = result.texture;
    if (loaded == null)
    {
      setStatus(result.error ?? 'Couldn\'t load the texture.', STATUS_ERROR_STYLE);
      validate();
      return;
    }

    texture = loaded;
    detectAnimations();

    // Fill in the ID and name from the file, if they're empty.
    if (trimmed(newCharacterId).length == 0) newCharacterId.text = idFromPath(loaded.path);
    if (trimmed(newCharacterName).length == 0) newCharacterName.text = nameFromId(newCharacterId.text ?? '');

    validate();
  }

  /**
   * Find the standard animations in every texture, and list them.
   */
  function detectAnimations():Void
  {
    var texture:Null<AssetEditorCharacterTexture> = this.texture;
    if (texture == null) return;

    var animations = AssetEditorCharacterDataHandler.detectStandardAnimations(getAllTextures());
    showAnimations(animations);
    var textureCount:String = extraTextures.length > 0 ? ' + ${extraTextures.length} more' : '';
    setStatus('${texture.description}$textureCount, ${animations.length} standard animation${animations.length == 1 ? '' : 's'} found.', STATUS_OK_STYLE);
  }

  /**
   * The main texture, then every extra texture.
   */
  function getAllTextures():Array<AssetEditorCharacterTexture>
  {
    var texture:Null<AssetEditorCharacterTexture> = this.texture;
    return texture != null ? [texture].concat(extraTextures) : [];
  }

  /**
   * Add another texture.
   */
  function addExtraTexture(path:String):Void
  {
    if (texture == null)
    {
      setExtraStatus('Choose the main texture first.', STATUS_ERROR_STYLE);
      return;
    }

    var result = AssetEditorCharacterTexture.load(path);
    var loaded:Null<AssetEditorCharacterTexture> = result.texture;
    if (loaded == null)
    {
      setExtraStatus(result.error ?? 'Couldn\'t load the texture.', STATUS_ERROR_STYLE);
      return;
    }
    for (existing in getAllTextures())
    {
      if (existing.path != loaded.path) continue;
      setExtraStatus('That texture is already added.', STATUS_ERROR_STYLE);
      return;
    }

    extraTextures.push(loaded);
    setExtraStatus('Added ${AssetEditorCharacterDataHandler.textureName(loaded.path)}.', STATUS_OK_STYLE);
    refreshExtraTextures();
    detectAnimations();
  }

  function refreshExtraTextures():Void
  {
    newCharacterExtraTextures.removeAllComponents();

    for (extra in extraTextures)
    {
      var row:HBox = new HBox();
      row.percentWidth = 100;

      var name:Label = new Label();
      name.text = AssetEditorCharacterDataHandler.textureName(extra.path);
      name.percentWidth = 100;
      name.verticalAlign = 'center';
      row.addComponent(name);

      var kind:Label = new Label();
      kind.text = extra.type == ANIMATE_ATLAS ? 'Texture atlas' : 'Spritesheet';
      kind.styleString = STATUS_DIM_STYLE;
      kind.verticalAlign = 'center';
      row.addComponent(kind);

      var remove:Button = new Button();
      remove.text = '-';
      remove.width = 28;
      remove.tooltip = 'Remove this texture.';
      remove.onClick = function(_)
      {
        extraTextures.remove(extra);
        setExtraStatus('Removed ${AssetEditorCharacterDataHandler.textureName(extra.path)}.', STATUS_DIM_STYLE);
        refreshExtraTextures();
        detectAnimations();
      };
      row.addComponent(remove);

      newCharacterExtraTextures.addComponent(row);
    }
  }

  function setExtraStatus(text:String, style:String):Void
  {
    newCharacterExtraStatus.text = text;
    newCharacterExtraStatus.styleString = style;
  }

  /**
   * List every prefix in every texture, standard animations first.
   */
  function showAnimations(animations:Array<{name:String, prefix:String, animType:String, texture:Int}>):Void
  {
    clearAnimations();

    for (anim in animations)
      addAnimationRow(anim.name, anim.prefix, anim.animType, anim.texture, true);

    for (i => texture in getAllTextures())
    {
      var prefixes:Array<{name:String, animType:String}> = texture.listPrefixes();
      // Only list a texture atlas's symbols when it has no frame labels.
      var hasLabels:Bool = prefixes.exists(entry -> entry.animType == 'framelabel');

      for (entry in prefixes)
      {
        if (hasLabels && entry.animType == 'symbol') continue;
        // Skip the prefixes the standard animations already use.
        if (animations.exists(anim -> anim.texture == i && anim.prefix == entry.name && anim.animType == entry.animType)) continue;
        addAnimationRow(animationNameFromPrefix(entry.name), entry.name, entry.animType, i, false);
      }
    }

    if (animationRows.length == 0)
    {
      var empty:Label = new Label();
      empty.text = 'No animations found. You can add them in the Animation tab after.';
      empty.styleString = STATUS_DIM_STYLE + ' padding: 4px;';
      empty.percentWidth = 100;
      newCharacterAnimations.addComponent(empty);
    }
  }

  function addAnimationRow(name:String, prefix:String, animType:String, texture:Int, selected:Bool):Void
  {
    var row:HBox = new HBox();
    row.percentWidth = 100;

    var checkbox:CheckBox = new CheckBox();
    checkbox.selected = selected;
    checkbox.verticalAlign = 'center';
    row.addComponent(checkbox);

    var nameField:TextField = new TextField();
    nameField.text = name;
    nameField.width = 150;
    nameField.tooltip = 'The animation\'s name.';
    row.addComponent(nameField);

    var prefixLabel:Label = new Label();
    var suffix:String = switch (animType)
    {
      case 'framelabel': ' (Label)';
      case 'symbol': ' (Symbol)';
      default: '';
    };
    // Say which texture the animation is in, unless it's the main one.
    var textureNote:String = texture > 0 ? ' [${AssetEditorCharacterDataHandler.textureName(extraTextures[texture - 1].path)}]' : '';
    prefixLabel.text = prefix + suffix + textureNote;
    prefixLabel.styleString = STATUS_DIM_STYLE;
    prefixLabel.verticalAlign = 'center';
    prefixLabel.percentWidth = 100;
    row.addComponent(prefixLabel);

    newCharacterAnimations.addComponent(row);
    animationRows.push({
      checkbox: checkbox,
      nameField: nameField,
      prefix: prefix,
      animType: animType,
      texture: texture
    });
  }

  /**
   * Turn a prefix into an animation name. `Death Intro` becomes `deathIntro`.
   */
  static function animationNameFromPrefix(prefix:String):String
  {
    var words:Array<String> = ~/[^A-Za-z0-9]+/g.split(prefix).filter(word -> word.length > 0);
    if (words.length == 0) return prefix;
    return [for (i => word in words) i == 0 ? word.toLowerCase() : word.charAt(0).toUpperCase() + word.substr(1).toLowerCase()].join('');
  }

  function clearAnimations():Void
  {
    newCharacterAnimations.removeAllComponents();
    animationRows = [];
  }

  /**
   * Check whether the character can be made, and show an error if not.
   */
  function validate():Bool
  {
    var error:Null<String> = null;
    var charId:String = trimmed(newCharacterId);

    if (texture == null && variationParentId == null) error = '';
    else if (charId.length == 0) error = 'Enter a character ID.';
    else if (!VALID_ID.match(charId)) error = 'IDs can only use lowercase letters, numbers, - and _.';
    else if (CharacterRegistry.instance.fetchCharacterData(charId) != null) error = 'A character with the ID "$charId" already exists.';
    else if (trimmed(newCharacterName).length == 0) error = 'Enter a name.';

    newCharacterError.text = error ?? '';
    newCharacterCreate.disabled = error != null;
    return error == null;
  }

  /**
   * Make the character as a variation of its parent.
   */
  function createVariation(parentId:String):Void
  {
    var charId:String = trimmed(newCharacterId);
    var variationName:String = trimmed(newCharacterVariationName);
    var data:Null<CharacterData> = AssetEditorCharacterDataHandler.makeVariationData(parentId, charId, variationName.length > 0 ? variationName : charId);
    if (data == null)
    {
      newCharacterError.text = 'Couldn\'t copy the character data.';
      return;
    }
    data.name = trimmed(newCharacterName);

    var texture:Null<AssetEditorCharacterTexture> = this.texture;
    if (texture == null)
    {
      assetEditorState.performCommand(new CreateVariationCommand(parentId, charId, data));
      assetEditorState.beginCharacterPlacement(charId);
    }
    else
    {
      var mainIsAtlas:Bool = texture.type == ANIMATE_ATLAS;
      var multi:Bool = data.renderType == CharacterRenderType.MultiAnimateAtlas || data.renderType == CharacterRenderType.MultiSparrow;
      var extras:Array<AssetEditorCharacterTexture> = [];
      if (multi)
      {
        try
        {
          extras = inheritExtraTextures(parentId, data, mainIsAtlas);
        }
        catch (e:Dynamic)
        {
          newCharacterError.text = 'Couldn\'t copy the parent\'s textures: $e';
          return;
        }
      }
      else
        data.renderType = mainIsAtlas ? CharacterRenderType.AnimateAtlas : CharacterRenderType.Sparrow;
      data.assetPath = texture.path;
      assetEditorState.onCharacterCreated(charId, data, texture, extras);
    }
    hideDialog(DialogButton.APPLY);
  }

  /**
   * Point animations to parent textures.
   * @return The extra textures the animations use.
   */
  function inheritExtraTextures(parentId:String, data:CharacterData, mainIsAtlas:Bool):Array<AssetEditorCharacterTexture>
  {
    var animations:Array<AnimationData> = data.animations ?? [];
    var parentExtras:Array<AssetEditorCharacterTexture> = assetEditorState.createdCharacterExtraTextures.get(parentId) ?? [];
    var ownerId:String = assetEditorState.createdVariations.exists(parentId) ? (data.variation?.parent ?? parentId) : parentId;
    var loaded:Map<String, AssetEditorCharacterTexture> = [];
    for (anim in animations)
    {
      var path:Null<String> = anim.assetPath;
      if (path == null || path.length == 0 || path == data.assetPath || loaded.exists(path)) continue;
      // The parent's render type decides what kind of texture this is.
      loaded.set(path, parentExtras.find(extra -> extra.path == path)
        ?? AssetEditorSaveHandler.loadGameTexture(path, ownerId, AssetEditorCharacterDataHandler.isAtlasAnimation(data, anim)));
    }

    data.renderType = mainIsAtlas ? CharacterRenderType.MultiAnimateAtlas : CharacterRenderType.MultiSparrow;
    for (anim in animations)
    {
      var path:Null<String> = anim.assetPath;
      var extra:Null<AssetEditorCharacterTexture> = path != null ? loaded.get(path) : null;
      AssetEditorCharacterDataHandler.assignAnimationTexture(data, anim, {
        label: '',
        assetPath: extra?.path,
        atlas: extra != null ? extra.type == ANIMATE_ATLAS : mainIsAtlas
      });
    }
    return [for (extra in loaded) extra];
  }

  function createCharacter():Void
  {
    if (!validate()) return;
    var parentId:Null<String> = variationParentId;
    if (parentId != null)
    {
      createVariation(parentId);
      return;
    }

    var texture:Null<AssetEditorCharacterTexture> = this.texture;
    if (texture == null) return;

    var charId:String = trimmed(newCharacterId);
    var data:CharacterData = new CharacterData(trimmed(newCharacterName));
    var mainIsAtlas:Bool = texture.type == ANIMATE_ATLAS;
    if (extraTextures.length > 0) data.renderType = mainIsAtlas ? CharacterRenderType.MultiAnimateAtlas : CharacterRenderType.MultiSparrow;
    else
      data.renderType = mainIsAtlas ? CharacterRenderType.AnimateAtlas : CharacterRenderType.Sparrow;
    data.assetPath = texture.path;

    var animations:Array<AnimationData> = [];
    var usedNames:Array<String> = [];
    for (row in animationRows)
    {
      if (!row.checkbox.selected) continue;
      var name:String = trimmed(row.nameField);
      // Animations need a unique name.
      if (name.length == 0 || usedNames.contains(name))
      {
        newCharacterError.text = name.length == 0 ? 'Every ticked animation needs a name.' : 'Two animations are named "$name".';
        return;
      }
      usedNames.push(name);

      var anim:AnimationData = {
        name: name,
        prefix: row.prefix,
        offsets: [0, 0],
        looped: false,
        flipX: false,
        flipY: false,
        frameRate: CharacterData.DEFAULT_FRAMERATE,
        frameIndices: [],
        animType: row.animType.length > 0 ? row.animType : CharacterData.DEFAULT_ANIMTYPE
      };

      // Animations from an extra texture point at it.
      if (row.texture > 0)
      {
        var extra:AssetEditorCharacterTexture = extraTextures[row.texture - 1];
        AssetEditorCharacterDataHandler.assignAnimationTexture(data, anim, {
          label: '',
          assetPath: extra.path,
          atlas: extra.type == ANIMATE_ATLAS
        });
      }
      animations.push(anim);
    }
    data.animations = animations;

    var validated:Null<CharacterData> = CharacterData.validateCharacterData(charId, data);
    if (validated == null)
    {
      newCharacterError.text = 'Couldn\'t make the character data.';
      return;
    }

    assetEditorState.onCharacterCreated(charId, validated, texture, extraTextures);
    hideDialog(DialogButton.APPLY);
  }

  function setStatus(text:String, style:String):Void
  {
    newCharacterStatus.text = text;
    newCharacterStatus.styleString = style;
  }

  static function trimmed(field:TextField):String
  {
    return (field.text ?? '').trim();
  }

  /**
   * Turn a texture path into a character ID. `/mods/chars/Big Bob.xml` becomes `big-bob`.
   */
  static function idFromPath(path:String):String
  {
    var id:String = ~/[^a-z0-9_-]+/g.replace(AssetEditorCharacterDataHandler.textureName(path).toLowerCase(), '-');
    return ~/^-+|-+$/g.replace(id, '');
  }

  /**
   * Turn a character ID into a readable name. `big-bob` becomes `Big Bob`.
   */
  static function nameFromId(id:String):String
  {
    return [for (word in ~/[-_]+/g.split(id)) if (word.length > 0) word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
  }
}
#end
