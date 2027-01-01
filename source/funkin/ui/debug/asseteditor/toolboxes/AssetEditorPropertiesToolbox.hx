package funkin.ui.debug.asseteditor.toolboxes;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup;
import flixel.input.keyboard.FlxKey;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.data.animation.AnimationData;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.ui.debug.asseteditor.commands.EditNoteStyleDataCommand;
import haxe.ui.components.TextArea;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterData.CharacterVariationData;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageData;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Bopper;
import funkin.play.stage.Stage;
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorNoteStyleDataHandler;
import funkin.ui.debug.asseteditor.commands.CreateVariationCommand;
import funkin.ui.debug.asseteditor.commands.EditCharacterDataCommand;
import funkin.ui.debug.asseteditor.commands.EditStageDataCommand;
import funkin.ui.debug.asseteditor.commands.EditStagePropCommand;
import funkin.ui.debug.asseteditor.commands.MoveObjectCommand;
import funkin.ui.debug.asseteditor.commands.PlaceStageCharactersCommand;
import funkin.ui.debug.asseteditor.commands.RemoveObjectsCommand;
import funkin.ui.debug.asseteditor.commands.RemoveStagePropCommand;
import funkin.ui.debug.asseteditor.commands.SetPropLockedCommand;
import funkin.ui.debug.asseteditor.commands.SetPropShownCommand;
import funkin.ui.debug.asseteditor.components.AssetEditorCharacterSelectorMenu;
import funkin.ui.debug.asseteditor.components.AssetEditorColorPicker;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler.AssetEditorTextureInfo;
import funkin.ui.debug.asseteditor.handlers.AssetEditorLoadingHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;
import funkin.util.FileUtil;
import funkin.util.InputUtil;
import haxe.io.Path;
import haxe.ui.Toolkit;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Image;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.Slider;
import haxe.ui.components.TextField;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.TabView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.data.ArrayDataSource;
import haxe.ui.events.FocusEvent;
import haxe.ui.events.KeyboardEvent;
import haxe.ui.events.MouseEvent;
import haxe.ui.notifications.NotificationType;

/**
 * The toolbox which shows the properties of the selected object.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/asset-editor/toolboxes/properties.xml'))
class AssetEditorPropertiesToolbox extends AssetEditorBaseToolbox
{
  static final STATUS_OK_STYLE:String = 'color: #66CC66;';
  static final STATUS_ERROR_STYLE:String = 'color: #E06060;';
  static final STATUS_DIM_STYLE:String = 'color: #888888;';

  /**
   * What the prefix picker shows when the prefix isn't in the texture.
   */
  static final PREFIX_PICKER_PROMPT:String = 'Pick from texture...';

  static final METADATA_TAB_INDEX:Int = 0;

  static final ANIMATION_TAB_INDEX:Int = 1;

  var propertiesEmptyLabel:Label;
  var propertiesStageBox:VBox;
  var propertiesStageTitle:Label;
  var stageCharacterOpponent:Button;
  var stageCharacterGirlfriend:Button;
  var stageCharacterPlayer:Button;
  var stagePlaceCharacters:Button;
  var stageRemoveCharacters:Button;
  var stageAddProp:Button;
  var stageName:TextField;
  var stageCameraZoom:Slider;
  var stageCameraZoomLabel:Label;
  var stageCharacterRows:VBox;
  var stagePropsCount:Label;
  var stagePropsRows:VBox;
  var propertiesCharacterBox:VBox;
  var propertiesTitle:Label;
  var propertiesSharedLabel:Label;
  var metaName:TextField;
  var metaRenderType:Label;
  var metaAtlasBox:VBox;
  var metaAssetPath:Label;
  var metaScale:NumberStepper;
  var metaFlipX:CheckBox;
  var metaIsPixel:CheckBox;
  var metaOffsetX:NumberStepper;
  var metaOffsetY:NumberStepper;
  var metaWorkspaceX:NumberStepper;
  var metaWorkspaceY:NumberStepper;
  var metaCameraOffsetX:NumberStepper;
  var metaCameraOffsetY:NumberStepper;
  var metaDanceEvery:NumberStepper;
  var metaSingTime:NumberStepper;
  var metaStartingAnimation:DropDown;
  var metaHealthIcon:TextField;
  var metaVariationParentRow:HBox;
  var metaVariationParent:Label;
  var metaVariationNameRow:HBox;
  var metaVariationName:TextField;
  var metaNewVariation:Button;
  var metaNewVariationBox:VBox;
  var metaNewVariationId:TextField;
  var metaNewVariationName:TextField;
  var metaNewVariationStatus:Label;
  var metaNewVariationCreate:Button;
  var metaNewVariationCancel:Button;
  var animList:DropDown;
  var animAdd:Button;
  var animRemove:Button;
  var animAddBox:HBox;
  var animAddName:TextField;
  var animDetails:VBox;
  var animTextureLabel:Label;
  var animTexture:Label;
  var animPrefix:TextField;
  var animPrefixPicker:DropDown;
  var animPrefixStatus:Label;
  var animTypeLabel:Label;
  var animType:DropDown;
  var animIndices:TextField;
  var animFrameRate:NumberStepper;
  var animLooped:CheckBox;
  var animFlipX:CheckBox;
  var animFlipY:CheckBox;
  var animOffsetX:NumberStepper;
  var animOffsetY:NumberStepper;
  var animPreview:CheckBox;
  var animOnionSkin:CheckBox;
  var animOnionSkinLabel:Label;
  var animOnionSkinSet:Button;
  var propertiesTabs:TabView;
  var propertiesStageTabs:TabView;
  var stagePropsScroll:ScrollView;

  /**
   * Set while the fields are being filled in.
   */
  var refreshing:Bool = false;

  var currentCharId:Null<String> = null;

  var currentAnimName:Null<String> = null;

  /**
   * The character the prefix picker was last filled from.
   */
  var pickerKey:Null<String> = null;

  var textures:Array<AssetEditorTextureInfo> = [];

  /**
   * The prefixes in each texture, in the same order as `textures`.
   */
  var texturePrefixes:Array<Array<{name:String, animType:String}>> = [];

  var noteStylePanel:VBox;
  var noteStyleJson:TextArea;
  var noteStyleStatus:Label;
  var noteStyleOffsetType:DropDown;
  var noteStyleOffsetX:NumberStepper;
  var noteStyleOffsetY:NumberStepper;
  var noteStyleScale:NumberStepper;
  var noteStyleEnabled:CheckBox;
  var noteStyleAlpha:NumberStepper;
  var noteStyleBlend:DropDown;
  var noteStyleSplashSettings:VBox;
  var noteStyleReferenceVisible:CheckBox;

  function makeNoteStyleLabel(value:String):Label
  {
    var label = new Label();
    label.text = value;
    return label;
  }

  function bindNoteStylePanel():Void
  {
    noteStylePanel = new VBox();
    noteStylePanel.percentWidth = 100;
    noteStylePanel.hidden = true;
    var title = new Label();
    title.text = 'Note Style Data';
    noteStylePanel.addComponent(title);

    noteStyleReferenceVisible = new CheckBox();
    noteStyleReferenceVisible.text = 'Show Reference Strumline';
    noteStyleReferenceVisible.selected = true;
    noteStyleReferenceVisible.onChange = _ ->
    {
      var object = assetEditorState.getSelectedObject();
      if (object != null && object.category == NOTESTYLE)
        AssetEditorNoteStyleDataHandler.setReferenceVisible(object, noteStyleReferenceVisible.selected);
    };
    noteStylePanel.addComponent(noteStyleReferenceVisible);

    // Offset editor, following the controls from the original NoteStyle mod.
    noteStyleOffsetType = new DropDown();
    noteStyleOffsetType.percentWidth = 100;
    noteStyleOffsetType.dataSource.add({text: 'Strumline', id: 'noteStrumline'});
    noteStyleOffsetType.dataSource.add({text: 'Note Splash', id: 'noteSplash'});
    noteStyleOffsetType.dataSource.add({text: 'Hold Cover', id: 'holdNoteCover'});
    noteStyleOffsetType.selectedIndex = 0;
    noteStylePanel.addComponent(makeNoteStyleLabel('Offset Type'));
    noteStylePanel.addComponent(noteStyleOffsetType);

    var offsetRow = new HBox();
    offsetRow.percentWidth = 100;

    var offsetXColumn = new VBox();
    offsetXColumn.percentWidth = 50;
    offsetXColumn.addComponent(makeNoteStyleLabel('Offset X'));
    noteStyleOffsetX = new NumberStepper();
    noteStyleOffsetX.percentWidth = 100;
    noteStyleOffsetX.step = 1;
    offsetXColumn.addComponent(noteStyleOffsetX);

    var offsetYColumn = new VBox();
    offsetYColumn.percentWidth = 50;
    offsetYColumn.addComponent(makeNoteStyleLabel('Offset Y'));
    noteStyleOffsetY = new NumberStepper();
    noteStyleOffsetY.percentWidth = 100;
    noteStyleOffsetY.step = 1;
    offsetYColumn.addComponent(noteStyleOffsetY);

    offsetRow.addComponent(offsetXColumn);
    offsetRow.addComponent(offsetYColumn);
    noteStylePanel.addComponent(offsetRow);

    noteStylePanel.addComponent(makeNoteStyleLabel('Scale'));
    noteStyleScale = new NumberStepper();
    noteStyleScale.percentWidth = 100;
    noteStyleScale.pos = 1;
    noteStyleScale.step = 0.1;
    noteStylePanel.addComponent(noteStyleScale);

    noteStyleEnabled = new CheckBox();
    noteStyleEnabled.text = 'Enabled';
    noteStylePanel.addComponent(noteStyleEnabled);

    noteStyleSplashSettings = new VBox();
    noteStyleSplashSettings.percentWidth = 100;
    noteStyleSplashSettings.addComponent(makeNoteStyleLabel('Alpha'));
    noteStyleAlpha = new NumberStepper();
    noteStyleAlpha.percentWidth = 100;
    noteStyleAlpha.pos = 1;
    noteStyleAlpha.step = 0.1;
    noteStyleSplashSettings.addComponent(noteStyleAlpha);
    noteStyleSplashSettings.addComponent(makeNoteStyleLabel('Blend Mode'));
    noteStyleBlend = new DropDown();
    noteStyleBlend.percentWidth = 100;
    for (blend in [
      'NONE', 'ADD', 'DARKEN', 'DIFFERENCE', 'HARDLIGHT', 'INVERT',
      'LIGHTEN', 'MULTIPLY', 'OVERLAY', 'SCREEN', 'SUBTRACT',
      'COLORDODGE', 'COLORBURN', 'SOFTLIGHT', 'EXCLUSION', 'HUE',
      'SATURATION', 'COLOR', 'LUMINOSITY'
    ])
    {
      noteStyleBlend.dataSource.add({text: blend});
    }
    noteStyleSplashSettings.addComponent(noteStyleBlend);
    noteStylePanel.addComponent(noteStyleSplashSettings);

    noteStyleOffsetType.onChange = _ -> refreshNoteStyleOffsetControls();
    noteStyleOffsetX.onChange = _ -> applyNoteStyleOffsetControls();
    noteStyleOffsetY.onChange = _ -> applyNoteStyleOffsetControls();
    noteStyleScale.onChange = _ -> applyNoteStyleOffsetControls();
    noteStyleEnabled.onChange = _ -> applyNoteStyleOffsetControls();
    noteStyleAlpha.onChange = _ -> applyNoteStyleOffsetControls();
    noteStyleBlend.onChange = _ -> applyNoteStyleOffsetControls();

    noteStyleJson = new TextArea();
    noteStyleJson.percentWidth = 100;
    noteStyleJson.height = 360;
    noteStylePanel.addComponent(noteStyleJson);
    var apply = new Button();
    apply.text = 'Apply JSON';
    apply.onClick = _ -> applyNoteStyleJson();
    noteStylePanel.addComponent(apply);
    noteStyleStatus = new Label();
    noteStylePanel.addComponent(noteStyleStatus);
    propertiesEmptyLabel.parentComponent.addComponent(noteStylePanel);
  }

  /**
   * Get an asset from this NoteStyle or one of its fallback styles.
   * This mirrors NoteStyle's fallback lookup without changing the source data.
   */
  function getEffectiveNoteStyleAsset(data:NoteStyleData, key:String):Dynamic
  {
    var asset:Dynamic = Reflect.field(data.assets, key);
    if (asset != null) return asset;

    var fallbackId:Null<String> = data.fallback;
    while (fallbackId != null)
    {
      var fallback = NoteStyleRegistry.instance.fetchEntry(fallbackId);
      if (fallback == null) break;

      asset = Reflect.field(fallback._data.assets, key);
      if (asset != null) return asset;
      fallbackId = fallback._data.fallback;
    }
    return null;
  }

  function noteStyleAssetNumber(asset:Dynamic, field:String, defaultValue:Float):Float
  {
    if (asset == null) return defaultValue;
    var value:Dynamic = Reflect.field(asset, field);
    return value == null ? defaultValue : value;
  }

  function noteStyleAssetOffset(asset:Dynamic, index:Int):Float
  {
    if (asset == null) return 0;
    var offsets:Dynamic = Reflect.field(asset, 'offsets');
    if (offsets == null || offsets.length <= index) return 0;
    return offsets[index];
  }

  function noteStyleAssetDataValue(asset:Dynamic, field:String, defaultValue:Dynamic):Dynamic
  {
    if (asset == null) return defaultValue;
    var data:Dynamic = Reflect.field(asset, 'data');
    if (data == null) return defaultValue;
    var value:Dynamic = Reflect.field(data, field);
    return value == null ? defaultValue : value;
  }

  /** Create a local copy of an inherited asset before editing it. */
  function getOrCreateLocalNoteStyleAsset(data:NoteStyleData, key:String):Dynamic
  {
    var asset:Dynamic = Reflect.field(data.assets, key);
    if (asset != null) return asset;

    var inherited:Dynamic = getEffectiveNoteStyleAsset(data, key);
    if (inherited != null)
      asset = haxe.Json.parse(haxe.Json.stringify(inherited));
    else
      asset = {assetPath: null, scale: 1.0, offsets: [0.0, 0.0], alpha: 1.0, data: {}};

    Reflect.setField(data.assets, key, asset);
    return asset;
  }

  function refreshNoteStyleOffsetControls():Void
  {
    var object = assetEditorState.getSelectedObject();
    if (object == null || object.category != NOTESTYLE || object.noteStyleData == null) return;

    var selectedItem = noteStyleOffsetType.selectedItem;
    if (selectedItem == null) return;
    var key:String = selectedItem.id;
    var asset:Dynamic = getEffectiveNoteStyleAsset(object.noteStyleData, key);

    refreshing = true;
    noteStyleReferenceVisible.hidden = object.id == 'funkin';
    noteStyleReferenceVisible.selected = object.noteStyleReferenceVisible;
    noteStyleOffsetX.pos = noteStyleAssetOffset(asset, 0);
    noteStyleOffsetY.pos = noteStyleAssetOffset(asset, 1);
    noteStyleScale.pos = noteStyleAssetNumber(asset, 'scale', 1.0);

    noteStyleEnabled.hidden = key == 'noteStrumline';
    noteStyleSplashSettings.hidden = key != 'noteSplash';

    if (key == 'noteSplash')
    {
      noteStyleEnabled.selected = noteStyleAssetDataValue(asset, 'enabled', false);
      noteStyleAlpha.pos = noteStyleAssetNumber(asset, 'alpha', 1.0);
      var blend:String = noteStyleAssetDataValue(asset, 'blendMode', 'normal');
      var blendIndex:Int = 0;
      for (i in 0...noteStyleBlend.dataSource.size)
      {
        var item = noteStyleBlend.dataSource.get(i);
        if (item.text.toLowerCase() == blend.toLowerCase())
        {
          blendIndex = i;
          break;
        }
      }
      noteStyleBlend.selectedIndex = blendIndex;
    }
    else if (key == 'holdNoteCover')
    {
      noteStyleEnabled.selected = noteStyleAssetDataValue(asset, 'enabled', false);
    }
    refreshing = false;
  }

  function applyNoteStyleOffsetControls():Void
  {
    if (refreshing) return;

    var object = assetEditorState.getSelectedObject();
    if (object == null || object.category != NOTESTYLE || object.noteStyleData == null) return;
    var selectedItem = noteStyleOffsetType.selectedItem;
    if (selectedItem == null) return;

    var key:String = selectedItem.id;
    var before:NoteStyleData = object.noteStyleData;
    var after:NoteStyleData = cast haxe.Json.parse(haxe.Json.stringify(before));
    var asset:Dynamic = getOrCreateLocalNoteStyleAsset(after, key);

    Reflect.setField(asset, 'offsets', [noteStyleOffsetX.pos, noteStyleOffsetY.pos]);
    Reflect.setField(asset, 'scale', noteStyleScale.pos);

    if (key == 'noteSplash')
    {
      var assetData:Dynamic = Reflect.field(asset, 'data');
      if (assetData == null)
      {
        assetData = {};
        Reflect.setField(asset, 'data', assetData);
      }
      Reflect.setField(asset, 'alpha', noteStyleAlpha.pos);
      var blend:String = noteStyleBlend.selectedItem == null ? 'normal' : noteStyleBlend.selectedItem.text.toLowerCase();
      Reflect.setField(assetData, 'enabled', noteStyleEnabled.selected);
      Reflect.setField(assetData, 'blendMode', blend == 'none' ? 'normal' : blend);
    }
    else if (key == 'holdNoteCover')
    {
      var assetData:Dynamic = Reflect.field(asset, 'data');
      if (assetData == null)
      {
        assetData = {};
        Reflect.setField(asset, 'data', assetData);
      }
      Reflect.setField(assetData, 'enabled', noteStyleEnabled.selected);
    }

    assetEditorState.performCommand(new EditNoteStyleDataCommand(
      object.id,
      before,
      after,
      'Edit Note Style Offsets',
      'notestyle-offset-' + key
    ));

    noteStyleJson.text = haxe.Json.stringify(object.noteStyleData, null, '  ');
    noteStyleStatus.text = 'Offset updated';
    refreshNoteStyleOffsetControls();
  }

  function applyNoteStyleJson():Void
  {
    var object = assetEditorState.getSelectedObject();
    if (object == null || object.category != NOTESTYLE || object.noteStyleData == null) return;
    try
    {
      var parsed:Dynamic = haxe.Json.parse(noteStyleJson.text ?? '');
      if (parsed == null || !Std.isOfType(parsed.name, String) || !Std.isOfType(parsed.author, String)
        || !Std.isOfType(parsed.version, String) || parsed.assets == null)
        throw 'Expected version, name, author and assets.';
      var after:NoteStyleData = cast parsed;
      assetEditorState.performCommand(new EditNoteStyleDataCommand(object.id, object.noteStyleData, after, 'Edit Note Style'));
      noteStyleStatus.text = 'Applied';
    }
    catch (e:Dynamic)
    {
      noteStyleStatus.text = 'Could not apply: $e';
    }
  }

  // Named differently from the base class param, since haxeui makes a field from each constructor param.
  public function new(assetEditorState2:AssetEditorState)
  {
    super(assetEditorState2);

    bindNoteStylePanel();
    bindMetadataFields();
    bindStageFields();
    bindAnimationFields();
    registerEvent(MouseEvent.RIGHT_CLICK, onBuildTabRightClick);

    refresh();
  }

  /**
   * The character the toolbox shows, if the selected object is one.
   */
  function getPrimaryCharacter():Null<BaseCharacter>
  {
    return assetEditorState.getSelectedCharacter();
  }

  function getCharacterData():Null<CharacterData>
  {
    return currentCharId != null ? CharacterRegistry.instance.fetchCharacterData(currentCharId) : null;
  }

  function getCurrentAnimation():Null<AnimationData>
  {
    var data:Null<CharacterData> = getCharacterData();
    return data != null ? getAnimation(data, currentAnimName) : null;
  }

  /**
   * Get the character data to edit, backing it up first.
   */
  function editData():Null<CharacterData>
  {
    if (currentCharId == null) return null;
    return AssetEditorCharacterDataHandler.editCharacterData(assetEditorState, currentCharId);
  }

  /**
   * Fill in fields without it counting as an edit.
   */
  function withoutEdits(fill:Void->Void):Void
  {
    var wasRefreshing:Bool = refreshing;
    refreshing = true;
    fill();
    refreshing = wasRefreshing;
  }

  // ==============================
  // METADATA
  // ==============================

  function bindMetadataFields():Void
  {
    metaName.onChange = function(_)
    {
      editMetadata('Rename Character', 'name', data -> data.name = metaName.text ?? '');
      updateTitle();
    };
    metaScale.onChange = _ -> editMetadata('Change Scale', 'scale', data -> data.scale = metaScale.pos);
    metaFlipX.onChange = _ -> editMetadata('Toggle Flip X', null, data -> data.flipX = metaFlipX.selected);
    metaIsPixel.onChange = _ -> editMetadata('Toggle Pixel', null, data -> data.isPixel = metaIsPixel.selected);
    var updateOffsets = _ -> editMetadata('Change Offsets', 'offsets', data -> data.offsets = [metaOffsetX.pos, metaOffsetY.pos]);
    metaOffsetX.onChange = updateOffsets;
    metaOffsetY.onChange = updateOffsets;
    var updateWorkspacePosition = function(_)
    {
      if (refreshing) return;
      var object:Null<AssetEditorObject> = assetEditorState.getSelectedObject();
      if (object == null || object.character == null || object.parentStage != null) return;
      var from:Array<Float> = [object.sprite.x, object.sprite.y];
      var to:Array<Float> = [metaWorkspaceX.pos, metaWorkspaceY.pos];
      assetEditorState.performCommand(new MoveObjectCommand(object, from, to));
    };
    metaWorkspaceX.onChange = updateWorkspacePosition;
    metaWorkspaceY.onChange = updateWorkspacePosition;
    var updateCameraOffsets = _ -> editMetadata('Change Camera Offsets', 'cameraOffsets',
      data -> data.cameraOffsets = [metaCameraOffsetX.pos, metaCameraOffsetY.pos]);
    metaCameraOffsetX.onChange = updateCameraOffsets;
    metaCameraOffsetY.onChange = updateCameraOffsets;
    metaDanceEvery.onChange = _ -> editMetadata('Change Dance Every', 'danceEvery', data -> data.danceEvery = metaDanceEvery.pos);
    metaSingTime.onChange = _ -> editMetadata('Change Sing Time', 'singTime', data -> data.singTime = metaSingTime.pos);
    metaStartingAnimation.onChange = function(_)
    {
      var name:Null<String> = metaStartingAnimation.selectedItem?.text;
      if (name != null) editMetadata('Change Starting Animation', null, data -> data.startingAnimation = name);
    };
    metaHealthIcon.onChange = _ -> editMetadata('Change Health Icon', 'healthIcon', function(data)
    {
      var iconId:String = (metaHealthIcon.text ?? '').trim();
      if (data.healthIcon == null) data.healthIcon = {id: iconId};
      else
        data.healthIcon.id = iconId;
    });
    metaVariationName.onChange = _ -> editMetadata('Rename Variation', 'variationName', function(data)
    {
      var name:String = (metaVariationName.text ?? '').trim();
      if (data.variation != null) data.variation.name = name.length > 0 ? name : null;
    });

    metaNewVariation.onClick = _ -> openNewVariationBox();
    metaNewVariationCreate.onClick = _ -> submitNewVariation();
    metaNewVariationCancel.onClick = _ -> closeNewVariationBox();
    for (field in [metaNewVariationId, metaNewVariationName])
    {
      field.registerEvent(KeyboardEvent.KEY_DOWN, function(event:KeyboardEvent)
      {
        if (event.keyCode == FlxKey.ENTER) submitNewVariation();
        else if (event.keyCode == FlxKey.ESCAPE) closeNewVariationBox();
      });
    }
    metaNewVariationId.onChange = _ -> validateNewVariationId();
  }

  /**
   * Show the fields for a new variation of the character.
   */
  function openNewVariationBox():Void
  {
    if (currentCharId == null) return;
    var baseId:String = CharacterRegistry.instance.getBaseCharacterId(currentCharId) ?? currentCharId;
    var id:String = '$baseId-variation';
    var number:Int = 2;
    while (CharacterRegistry.instance.fetchCharacterData(id) != null) id = '$baseId-variation${number++}';

    metaNewVariationBox.hidden = false;
    metaNewVariationId.text = id;
    metaNewVariationName.text = '';
    validateNewVariationId();
    metaNewVariationId.focus = true;
  }

  function closeNewVariationBox():Void
  {
    metaNewVariationBox.hidden = true;
  }

  /**
   * Show what's wrong with the new variation's ID, if anything.
   * @return The ID, or `null` if it can't be used.
   */
  function validateNewVariationId():Null<String>
  {
    var id:String = (metaNewVariationId.text ?? '').trim();
    var error:Null<String> = null;
    if (id.length == 0) error = 'Enter an ID.';
    else if (!~/^[a-zA-Z0-9_-]+$/.match(id)) error = 'Use only letters, numbers, - and _.';
    else if (CharacterRegistry.instance.fetchCharacterData(id) != null) error = '"$id" is already a character.';

    metaNewVariationStatus.text = error ?? '';
    metaNewVariationStatus.styleString = error != null ? STATUS_ERROR_STYLE : STATUS_DIM_STYLE;
    metaNewVariationCreate.disabled = error != null;
    return error == null ? id : null;
  }

  /**
   * Make the variation and start placing it.
   */
  function submitNewVariation():Void
  {
    var parentId:Null<String> = currentCharId;
    var id:Null<String> = validateNewVariationId();
    if (parentId == null || id == null) return;

    var name:String = (metaNewVariationName.text ?? '').trim();
    var data:Null<CharacterData> = AssetEditorCharacterDataHandler.makeVariationData(parentId, id, name.length > 0 ? name : id);
    if (data == null)
    {
      metaNewVariationStatus.text = 'Couldn\'t copy the character data.';
      metaNewVariationStatus.styleString = STATUS_ERROR_STYLE;
      return;
    }

    closeNewVariationBox();
    assetEditorState.performCommand(new CreateVariationCommand(parentId, id, data));
    assetEditorState.beginCharacterPlacement(id);
  }

  /**
   * Change the character data, then apply it to the characters.
   * @param mergeKey Changes with the same key in quick succession undo together, or `null` to never merge.
   */
  function editMetadata(description:String, mergeKey:Null<String>, change:CharacterData->Void):Void
  {
    if (refreshing) return;

    var data:Null<CharacterData> = editData();
    if (data == null) return;
    var edited:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, currentCharId);
    if (edited == null) return;

    change(edited);
    assetEditorState.performCommand(new EditCharacterDataCommand(currentCharId, data, edited, description, mergeKey, currentAnimName));
  }

  /**
   * Show where the selected character is in the workspace.
   */
  public function refreshWorkspacePosition():Void
  {
    var object:Null<AssetEditorObject> = assetEditorState.getSelectedObject();
    var locked:Bool = object == null || object.parentStage != null;
    var x:Float = object != null ? object.sprite.x : 0;
    var y:Float = object != null ? object.sprite.y : 0;
    withoutEdits(function()
    {
      metaWorkspaceX.pos = x;
      metaWorkspaceY.pos = y;
    });
    metaWorkspaceX.disabled = locked;
    metaWorkspaceY.disabled = locked;
  }

  function refreshMetadata(data:CharacterData):Void
  {
    metaName.text = data.name;
    metaRenderType.text = Std.string(data.renderType ?? CharacterData.DEFAULT_RENDERTYPE);
    metaAssetPath.text = data.assetPath ?? '';
    metaScale.pos = data.scale ?? CharacterData.DEFAULT_SCALE;
    metaFlipX.selected = data.flipX ?? CharacterData.DEFAULT_FLIPX;
    metaIsPixel.selected = data.isPixel ?? CharacterData.DEFAULT_ISPIXEL;
    var offsets:Array<Float> = data.offsets ?? CharacterData.DEFAULT_OFFSETS;
    metaOffsetX.pos = offsets[0];
    metaOffsetY.pos = offsets[1];
    refreshWorkspacePosition();
    var cameraOffsets:Array<Float> = data.cameraOffsets ?? [0, 0];
    metaCameraOffsetX.pos = cameraOffsets[0];
    metaCameraOffsetY.pos = cameraOffsets[1];
    metaDanceEvery.pos = data.danceEvery ?? CharacterData.DEFAULT_DANCEEVERY;
    metaSingTime.pos = data.singTime ?? CharacterData.DEFAULT_SINGTIME;
    metaHealthIcon.text = data.healthIcon?.id ?? '';

    var variation:Null<CharacterVariationData> = data.variation;
    metaVariationParentRow.hidden = variation == null;
    metaVariationNameRow.hidden = variation == null;
    if (variation != null)
    {
      var parentName:Null<String> = CharacterRegistry.instance.fetchCharacterData(variation.parent)?.name;
      metaVariationParent.text = parentName != null ? '$parentName (${variation.parent})' : '${variation.parent} (missing)';
      if (metaVariationName.text != (variation.name ?? '')) metaVariationName.text = variation.name ?? '';
    }

    refreshMetadataStartingAnimation(data);

    metaAtlasBox.removeAllComponents();
    if (AssetEditorCharacterDataHandler.isAtlasRenderType(data.renderType))
    {
      markFieldsMade();
      var body:VBox = addSection(metaAtlasBox, 'Texture Atlas', characterAtlasOpen, open -> characterAtlasOpen = open);
      var forcedRenderTexture:Bool = !(data.atlasSettings?.useRenderTexture ?? false) && (getPrimaryCharacter()?.useRenderTexture ?? false);
      fillAtlasSettings(body, data.atlasSettings, CharacterData.DEFAULT_ATLASSETTINGS,
        (field, change) -> if (!areFieldsSettling()) editMetadata('Change Atlas $field', null, d -> d.atlasSettings = copyAtlasSettings(d.atlasSettings, change)),
        forcedRenderTexture);
    }
  }

  // ==============================
  // ANIMATION
  // ==============================

  function bindAnimationFields():Void
  {
    animList.onChange = function(_)
    {
      if (refreshing) return;
      currentAnimName = animList.selectedItem?.text;
      refreshAnimationDetails();
    };

    animAdd.onClick = function(_)
    {
      animAddBox.hidden = false;
      animAddName.text = '';
      animAddName.focus = true;
    };
    animAddName.registerEvent(KeyboardEvent.KEY_DOWN, function(event:KeyboardEvent)
    {
      if (event.keyCode == FlxKey.ENTER) submitNewAnimation();
      else if (event.keyCode == FlxKey.ESCAPE) closeAddBox();
    });
    animAddName.registerEvent(FocusEvent.FOCUS_OUT, function(_)
    {
      if ((animAddName.text ?? '').trim().length > 0) submitNewAnimation();
      else
        closeAddBox();
    });

    animRemove.onClick = _ -> removeCurrentAnimation();

    animPrefix.onChange = function(_)
    {
      editAnimation('Prefix', 'prefix', function(anim)
      {
        anim.prefix = animPrefix.text ?? '';
        deriveTexture(anim);
      });
      refreshTextureDisplay();
    };
    animPrefixPicker.onChange = function(_)
    {
      if (refreshing) return;
      var item:Dynamic = animPrefixPicker.selectedItem;
      if (item == null) return;

      var prefix:String = item.prefix;
      var type:String = item.animType;
      var textureIndex:Int = item.texture;
      refreshing = true;
      animPrefix.text = prefix;
      if (type.length > 0) animType.selectedIndex = type == 'symbol' ? 1 : 0;
      refreshing = false;

      editAnimation('Prefix', null, function(anim)
      {
        anim.prefix = prefix;
        if (type.length > 0) anim.animType = type;
        assignTexture(anim, textureIndex);
      });
      refreshTextureDisplay();
    };
    animType.onChange = function(_)
    {
      var type:Null<String> = animType.selectedItem?.text;
      if (type == null) return;
      editAnimation('Type', null, function(anim)
      {
        anim.animType = type;
        deriveTexture(anim);
      });
      refreshTextureDisplay();
    };
    animIndices.onChange = function(_)
    {
      var indices:Null<Array<Int>> = AssetEditorCharacterDataHandler.parseFrameIndices(animIndices.text);
      // Invalid text is shown in the status, but not applied.
      if (indices == null)
      {
        updatePrefixStatus();
        return;
      }
      editAnimation('Frame Indices', 'frameIndices', anim -> anim.frameIndices = indices);
    };
    animFrameRate.onChange = _ -> editAnimation('Frame Rate', 'frameRate', anim -> anim.frameRate = Std.int(animFrameRate.pos));
    animLooped.onChange = _ -> editAnimation('Looping', null, anim -> anim.looped = animLooped.selected);
    animFlipX.onChange = _ -> editAnimation('Flip X', null, anim -> anim.flipX = animFlipX.selected);
    animFlipY.onChange = _ -> editAnimation('Flip Y', null, anim -> anim.flipY = animFlipY.selected);
    var updateOffsets = _ -> editAnimation('Offsets', 'offsets', anim -> anim.offsets = [animOffsetX.pos, animOffsetY.pos]);
    animOffsetX.onChange = updateOffsets;
    animOffsetY.onChange = updateOffsets;

    animPreview.onChange = _ -> updatePreview();
    animOnionSkin.onChange = function(_)
    {
      if (!refreshing) assetEditorState.onionSkinEnabled = animOnionSkin.selected;
    };
    animOnionSkinSet.onClick = _ -> useAsOnionSkin();

    animPreview.tooltip = 'Keep playing this animation on the selected characters, on a loop. (P)';
    animOnionSkin.tooltip = 'Show an animation behind the selected character, to line up offsets. Use as Onion Skin picks which one. (F)';
  }

  function getAnimation(data:CharacterData, name:Null<String>):Null<AnimationData>
  {
    if (name == null || data.animations == null) return null;
    for (anim in data.animations)
    {
      if (anim.name == name) return anim;
    }
    return null;
  }

  /**
   * Change the current animation's data, then rebuild it on the characters.
   * @param property What is changed, for the Edit menu.
   */
  function editAnimation(property:String, mergeKey:Null<String>, change:AnimationData->Void):Void
  {
    if (refreshing) return;

    var animName:Null<String> = currentAnimName;
    var data:Null<CharacterData> = editData();
    if (data == null || animName == null || getAnimation(data, animName) == null) return;
    var edited:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, currentCharId);
    var anim:Null<AnimationData> = edited != null ? getAnimation(edited, animName) : null;
    if (edited == null || anim == null) return;

    change(anim);
    var key:Null<String> = mergeKey != null ? '$animName:$mergeKey' : null;
    assetEditorState.performCommand(new EditCharacterDataCommand(currentCharId, data, edited, 'Change "$animName" $property', key, animName));
    updatePrefixStatus();
  }

  function submitNewAnimation():Void
  {
    var name:String = (animAddName.text ?? '').trim();
    if (name.length == 0)
    {
      closeAddBox();
      return;
    }

    var data:Null<CharacterData> = editData();
    if (data == null) return;

    if (getAnimation(data, name) != null)
    {
      // Already exists, so just show it.
      closeAddBox();
      currentAnimName = name;
      refreshAnimations(data);
      return;
    }

    var edited:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, currentCharId);
    if (edited == null) return;

    var primary:Null<BaseCharacter> = getPrimaryCharacter();
    var detected = primary != null ? AssetEditorCharacterDataHandler.detectAnimationPrefix(assetEditorState, primary, name) : null;

    var anim:AnimationData = {
      name: name,
      prefix: detected?.name ?? '',
      offsets: [0, 0],
      looped: false,
      flipX: false,
      flipY: false,
      frameRate: CharacterData.DEFAULT_FRAMERATE,
      frameIndices: [],
      animType: (detected != null && detected.animType.length > 0) ? detected.animType : CharacterData.DEFAULT_ANIMTYPE
    };
    if (detected != null) AssetEditorCharacterDataHandler.assignAnimationTexture(edited, anim, detected.texture);
    if (edited.animations == null) edited.animations = [];
    edited.animations.push(anim);

    closeAddBox();
    var previousAnimName:Null<String> = currentAnimName;
    currentAnimName = name;
    assetEditorState.performCommand(new EditCharacterDataCommand(currentCharId, data, edited, 'Add Animation "$name"', null, previousAnimName, name));
    refreshAnimations(data);
    refreshStartingAnimations(data);
  }

  function closeAddBox():Void
  {
    animAddBox.hidden = true;
    animAddName.text = '';
  }

  function removeCurrentAnimation():Void
  {
    var data:Null<CharacterData> = editData();
    if (data == null || data.animations == null) return;
    var anim:Null<AnimationData> = getAnimation(data, currentAnimName);
    if (anim == null) return;

    var edited:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, currentCharId);
    if (edited == null || edited.animations == null) return;

    var removedName:String = anim.name;
    var index:Int = data.animations.indexOf(anim);
    edited.animations = edited.animations.filter(other -> other.name != removedName);

    // Select the next animation in the list.
    var next:Null<AnimationData> = edited.animations[Std.int(Math.min(index, edited.animations.length - 1))];
    currentAnimName = next?.name;
    assetEditorState.performCommand(
      new EditCharacterDataCommand(currentCharId, data, edited, 'Remove Animation "$removedName"', null, removedName, currentAnimName)
    );
    refreshAnimations(data);
    refreshStartingAnimations(data);
  }

  /**
   * Loop the current animation on the selected characters.
   */
  function updatePreview():Void
  {
    var enabled:Bool = animPreview.selected && currentCharId != null && currentAnimName != null;
    assetEditorState.previewCharacterId = enabled ? currentCharId : null;
    assetEditorState.previewAnimationName = enabled ? currentAnimName : null;
  }

  function refreshStartingAnimations(data:CharacterData):Void
  {
    withoutEdits(() -> refreshMetadataStartingAnimation(data));
  }

  function refreshMetadataStartingAnimation(data:CharacterData):Void
  {
    var startingAnimation:String = data.startingAnimation ?? CharacterData.DEFAULT_STARTINGANIM;
    metaStartingAnimation.dataSource.clear();
    var found:Bool = false;
    var animations:Array<AnimationData> = data.animations ?? [];
    for (i in 0...animations.length)
    {
      metaStartingAnimation.dataSource.add({text: animations[i].name});
      if (animations[i].name != startingAnimation) continue;
      metaStartingAnimation.selectedIndex = i;
      found = true;
    }

    if (!found) metaStartingAnimation.selectedIndex = -1;
    metaStartingAnimation.text = startingAnimation;
  }

  /**
   * Fill the animation list, keeping the current animation selected.
   */
  function refreshAnimations(data:CharacterData):Void
  {
    var animations:Array<AnimationData> = data.animations ?? [];
    if (getAnimation(data, currentAnimName) == null)
    {
      // Default to the starting animation, then the first one.
      var startingAnimation:String = data.startingAnimation ?? CharacterData.DEFAULT_STARTINGANIM;
      currentAnimName = getAnimation(data, startingAnimation) != null ? startingAnimation : animations[0]?.name;
    }

    withoutEdits(function()
    {
      animList.dataSource.clear();
      for (i in 0...animations.length)
      {
        animList.dataSource.add({text: animations[i].name});
        if (animations[i].name == currentAnimName) animList.selectedIndex = i;
      }
    });
    refreshAnimationDetails();
  }

  function refreshAnimationDetails():Void
  {
    var anim:Null<AnimationData> = getCurrentAnimation();

    animDetails.hidden = anim == null;
    animRemove.disabled = anim == null;
    updatePreview();
    if (anim == null) return;

    withoutEdits(function()
    {
      var primary:Null<BaseCharacter> = getPrimaryCharacter();
      if (primary != null) refreshPrefixPicker(primary);

      animPrefix.text = anim.prefix ?? '';
      animType.selectedIndex = (anim.animType ?? CharacterData.DEFAULT_ANIMTYPE) == 'symbol' ? 1 : 0;
      animIndices.text = AssetEditorCharacterDataHandler.formatFrameIndices(anim.frameIndices);
      animFrameRate.pos = anim.frameRate ?? CharacterData.DEFAULT_FRAMERATE;
      animLooped.selected = anim.looped ?? CharacterData.DEFAULT_LOOP;
      animFlipX.selected = anim.flipX ?? false;
      animFlipY.selected = anim.flipY ?? false;
      var offsets:Array<Float> = anim.offsets ?? [0, 0];
      animOffsetX.pos = offsets[0];
      animOffsetY.pos = offsets[1];
    });
    refreshTextureDisplay();
    refreshOnionSkinLabel();
  }

  /**
   * Show which texture the current animation uses, and the options that depend on it.
   */
  function refreshTextureDisplay():Void
  {
    var texture:Null<AssetEditorTextureInfo> = getCurrentTexture();
    animTexture.text = texture?.label ?? '';
    animTextureLabel.hidden = textures.length <= 1;
    animTexture.hidden = textures.length <= 1;

    // The atlas type only applies to texture atlases.
    var isAtlas:Bool = texture?.atlas ?? false;
    animTypeLabel.hidden = !isAtlas;
    animType.hidden = !isAtlas;

    updatePrefixStatus();
  }

  /**
   * Point an animation at whichever texture has its prefix.
   */
  function deriveTexture(anim:AnimationData):Void
  {
    var animType:String = anim.animType ?? CharacterData.DEFAULT_ANIMTYPE;
    for (i in 0...texturePrefixes.length)
    {
      for (entry in texturePrefixes[i])
      {
        // Spritesheet prefixes have no atlas type.
        if (entry.name == anim.prefix && (entry.animType == '' || entry.animType == animType))
        {
          assignTexture(anim, i);
          return;
        }
      }
    }
  }

  function assignTexture(anim:AnimationData, textureIndex:Int):Void
  {
    var texture:Null<AssetEditorTextureInfo> = textures[textureIndex];
    var data:Null<CharacterData> = getCharacterData();
    if (texture != null && data != null) AssetEditorCharacterDataHandler.assignAnimationTexture(data, anim, texture);
  }

  /**
   * Fill the prefix picker from every texture of the character.
   */
  function refreshPrefixPicker(primary:BaseCharacter):Void
  {
    if (pickerKey == primary.characterId) return;
    pickerKey = primary.characterId;

    textures = AssetEditorCharacterDataHandler.getCharacterTextures(assetEditorState, primary.characterId);
    texturePrefixes = [for (texture in textures) AssetEditorCharacterDataHandler.listTexturePrefixes(assetEditorState, primary, texture)];

    withoutEdits(function()
    {
      animPrefixPicker.dataSource.clear();
      for (i => texture in textures)
      {
        // Say which texture the prefix is from, unless it's the main one.
        var textureNote:String = i > 0 ? ' [${texture.label}]' : '';
        for (entry in texturePrefixes[i])
        {
          var suffix:String = switch (entry.animType)
          {
            case 'framelabel': ' (Label)';
            case 'symbol': ' (Symbol)';
            default: '';
          };
          animPrefixPicker.dataSource.add({
            text: entry.name + suffix + textureNote,
            prefix: entry.name,
            animType: entry.animType,
            texture: i
          });
        }
      }
    });
    syncPrefixPicker();
  }

  /**
   * Autofill the prefix and type from the texture.
   */
  function syncPrefixPicker():Void
  {
    var prefix:String = animPrefix.text ?? '';
    var type:String = animType.selectedItem?.text ?? CharacterData.DEFAULT_ANIMTYPE;

    var currentTexture:Null<AssetEditorTextureInfo> = getCurrentTexture();
    var textureIndex:Int = 0;
    for (i in 0...textures.length)
    {
      if (currentTexture != null && textures[i].assetPath == currentTexture.assetPath) textureIndex = i;
    }

    var index:Int = -1;
    for (i in 0...animPrefixPicker.dataSource.size)
    {
      var item:Dynamic = animPrefixPicker.dataSource.get(i);
      // Spritesheet entries have no atlas type.
      if (item.texture == textureIndex && item.prefix == prefix && (item.animType == '' || item.animType == type))
      {
        index = i;
        break;
      }
    }

    withoutEdits(function()
    {
      animPrefixPicker.selectedIndex = index;
      animPrefixPicker.text = index == -1 ? PREFIX_PICKER_PROMPT : animPrefixPicker.dataSource.get(index).text;
    });
  }

  /**
   * Check the prefix and frame indices exist in the texture, and show the result.
   */
  function updatePrefixStatus():Void
  {
    syncPrefixPicker();

    var primary:Null<BaseCharacter> = getPrimaryCharacter();
    var prefix:String = animPrefix.text ?? '';
    var type:String = animType.selectedItem?.text ?? CharacterData.DEFAULT_ANIMTYPE;

    if (primary == null) return;

    if (prefix.length == 0)
    {
      setStatus('Enter a prefix, or pick one from the texture.', STATUS_DIM_STYLE);
      return;
    }

    var atlas:Bool = getCurrentTexture()?.atlas ?? false;
    var frameCount:Int = AssetEditorCharacterDataHandler.countAnimationFrames(primary, prefix, type, atlas);
    if (frameCount == 0)
    {
      var kind:String = atlas ? (type == 'symbol' ? 'symbol' : 'frame label') : 'prefix';
      setStatus('No $kind "$prefix" in the texture.', STATUS_ERROR_STYLE);
      return;
    }

    var indices:Null<Array<Int>> = AssetEditorCharacterDataHandler.parseFrameIndices(animIndices.text);
    if (indices == null)
    {
      setStatus('Frame indices should look like "0-3, 5, 7".', STATUS_ERROR_STYLE);
      return;
    }

    var missing:Null<Int> = AssetEditorCharacterDataHandler.findMissingFrameIndex(primary, prefix, type, atlas, indices);
    if (missing != null)
    {
      setStatus('Found $frameCount frames, but frame $missing doesn\'t exist.', STATUS_ERROR_STYLE);
      return;
    }

    var used:String = indices.length > 0 ? ', using ${indices.length}' : '';
    setStatus('Found $frameCount frame${frameCount == 1 ? '' : 's'}$used.', STATUS_OK_STYLE);
  }

  function getCurrentTexture():Null<AssetEditorTextureInfo>
  {
    var anim:Null<AnimationData> = getCurrentAnimation();
    return anim != null ? AssetEditorCharacterDataHandler.getAnimationTexture(assetEditorState, currentCharId, anim) : null;
  }

  function setStatus(text:String, style:String):Void
  {
    animPrefixStatus.text = text;
    animPrefixStatus.styleString = style;
  }

  // ==============================
  // KEYBINDS
  // ==============================

  /**
   * Whether the Animation tab is open, with a character selected.
   */
  public function isAnimationTabActive():Bool
  {
    return isCharacterTabActive(ANIMATION_TAB_INDEX);
  }

  /**
   * Whether the Metadata tab is open, with a character selected.
   */
  public function isMetadataTabActive():Bool
  {
    return isCharacterTabActive(METADATA_TAB_INDEX);
  }

  function isCharacterTabActive(index:Int):Bool
  {
    if (hidden || currentCharId == null || propertiesCharacterBox.hidden) return false;
    if (!Screen.instance.rootComponents.contains(this)) return false;
    return propertiesTabs.pageIndex == index;
  }

  /**
   * Handle the Animation tab's keybinds. Called every frame.
   */
  public function handleAnimationKeybinds():Void
  {
    if (assetEditorState.isTextInputFocused || assetEditorState.isModalDialogOpen) return;

    var keys = FlxG.keys;
    var control:Bool = InputUtil.pressedControlOrCommand();

    // G flips the character in either tab.
    if (keys.justPressed.G && !control && (isMetadataTabActive() || isAnimationTabActive()))
    {
      setCheckbox(metaFlipX, !metaFlipX.selected);
      editMetadata('Toggle Flip X', null, data -> data.flipX = metaFlipX.selected);
    }

    if (!isAnimationTabActive()) return;
    var shift:Bool = keys.pressed.SHIFT;

    // Arrow keys move the offset, also while holding Ctrl (Cmd).
    var offsetStep:Float = control ? 1 : (shift ? 10 : 5);
    if (keys.justPressed.RIGHT) nudgeAnimationOffset(-offsetStep, 0);
    else if (keys.justPressed.LEFT) nudgeAnimationOffset(offsetStep, 0);
    else if (keys.justPressed.UP) nudgeAnimationOffset(0, offsetStep);
    else if (keys.justPressed.DOWN) nudgeAnimationOffset(0, -offsetStep);

    if (control) return;

    if (keys.justPressed.E || keys.justPressed.RBRACKET) stepAnimation(1);
    else if (keys.justPressed.Q || keys.justPressed.LBRACKET) stepAnimation(-1);

    var direction:Null<String> = null;
    if (keys.justPressed.W) direction = 'UP';
    else if (keys.justPressed.S) direction = 'DOWN';
    else if (keys.justPressed.A) direction = 'LEFT';
    else if (keys.justPressed.D) direction = 'RIGHT';
    if (direction != null) playOrSelectAnimation('sing$direction${shift ? 'miss' : ''}');

    if (keys.justPressed.SPACE)
    {
      var data:Null<CharacterData> = getCharacterData();
      if (data != null) playOrSelectAnimation(getAnimation(data, 'danceLeft') != null ? 'danceLeft' : 'idle');
    }

    if (keys.justPressed.ENTER) replayAnimation();

    if (keys.justPressed.P)
    {
      setCheckbox(animPreview, !animPreview.selected);
      updatePreview();
    }
    if (keys.justPressed.F)
    {
      setCheckbox(animOnionSkin, !animOnionSkin.selected);
      assetEditorState.onionSkinEnabled = animOnionSkin.selected;
    }
  }

  /**
   * Show the animation being edited in the onion skin, turning it on if needed.
   */
  function useAsOnionSkin():Void
  {
    if (currentCharId == null || currentAnimName == null) return;
    assetEditorState.setOnionSkinAnimation(currentCharId, currentAnimName);

    setCheckbox(animOnionSkin, true);
    assetEditorState.onionSkinEnabled = true;
    refreshOnionSkinLabel();
  }

  /**
   * Show which animation the onion skin shows, and whether it's the one being edited.
   */
  function refreshOnionSkinLabel():Void
  {
    var primary:Null<BaseCharacter> = getPrimaryCharacter();
    var onionAnimName:Null<String> = primary != null ? assetEditorState.getOnionSkinAnimation(primary) : null;
    animOnionSkinLabel.text = onionAnimName ?? 'None';
    animOnionSkinSet.disabled = currentAnimName == null || currentAnimName == onionAnimName;
  }

  /**
   * Tick or untick a checkbox, without it counting as an edit.
   */
  function setCheckbox(checkbox:CheckBox, value:Bool):Void
  {
    withoutEdits(() -> checkbox.selected = value);
  }

  /**
   * Switch to the next or previous animation, wrapping around.
   */
  function stepAnimation(direction:Int):Void
  {
    var data:Null<CharacterData> = getCharacterData();
    var animations:Array<AnimationData> = data?.animations ?? [];
    if (animations.length == 0) return;

    var current:Null<AnimationData> = getAnimation(data, currentAnimName);
    var index:Int = current != null ? animations.indexOf(current) : -1;
    index = (index + direction + animations.length) % animations.length;
    selectAnimation(animations[index].name);
  }

  /**
   * Replay the animation if it's already selected, otherwise switch to it.
   */
  function playOrSelectAnimation(name:String):Void
  {
    if (name == currentAnimName) replayAnimation();
    else
      selectAnimation(name);
  }

  /**
   * Select an animation by name, if it exists, and show its details.
   */
  function selectAnimation(name:String):Void
  {
    var data:Null<CharacterData> = getCharacterData();
    var anim:Null<AnimationData> = data != null ? getAnimation(data, name) : null;
    if (anim == null) return;

    currentAnimName = name;
    withoutEdits(() -> animList.selectedIndex = data.animations.indexOf(anim));

    refreshAnimationDetails();
    replayAnimation();
    assetEditorState.resetOnionSkin();
  }

  function replayAnimation():Void
  {
    if (currentAnimName == null) return;
    var character:Null<BaseCharacter> = getPrimaryCharacter();
    if (character != null && character.characterId == currentCharId) AssetEditorCharacterDataHandler.playCharacterAnimation(character, currentAnimName);
  }

  /**
   * Move the current animation's offset.
   */
  function nudgeAnimationOffset(x:Float, y:Float):Void
  {
    var anim:Null<AnimationData> = getCurrentAnimation();
    if (anim == null) return;

    var offsets:Array<Float> = anim.offsets ?? [0, 0];
    var newOffsets:Array<Float> = [offsets[0] + x, offsets[1] + y];
    editAnimation('Offsets', 'offsets', anim -> anim.offsets = newOffsets);
    showAnimationOffsets(newOffsets);
  }

  function showAnimationOffsets(offsets:Array<Float>):Void
  {
    withoutEdits(function()
    {
      animOffsetX.pos = offsets[0];
      animOffsetY.pos = offsets[1];
    });
  }

  // NoteStyle strumline dragging is kept separate from character animation dragging.
  var noteStyleDragStart:Null<FlxPoint> = null;
  var noteStyleDragScreenStart:FlxPoint = FlxPoint.get();
  var noteStyleDragObject:Null<AssetEditorObject> = null;
  var noteStyleDragLine:Null<FlxSprite> = null;
  var noteStyleDragBefore:Null<NoteStyleData> = null;
  var noteStyleDragStartOffsets:Array<Float> = [0, 0];
  var noteStyleDragStartLineX:Float = 0;
  var noteStyleDragStartLineY:Float = 0;
  var noteStyleDragMoved:Bool = false;

  var offsetDragStart:Null<FlxPoint> = null;
  var offsetDragStartOffsets:Array<Float> = [0, 0];
  var offsetDragCharacter:Null<BaseCharacter> = null;

  /**
   * Where the mouse was on the screen when the offset drag started, in game pixels.
   */
  var offsetDragScreenStart:FlxPoint = FlxPoint.get();

  /**
   * Whether the mouse moved far enough for the offset drag to change anything.
   */
  var offsetDragMoved:Bool = false;

  /**
   * How far the mouse has to move from where it was pressed before an offset drag changes anything, in game pixels.
   */
  static final OFFSET_DRAG_THRESHOLD:Float = 6;

  /**
   * The character data from when the drag started.
   */
  var offsetDragBefore:Null<CharacterData> = null;

  var offsetDragCharId:Null<String> = null;
  var offsetDragAnimName:Null<String> = null;

  /**
   * Drag the current animation's offset with the mouse.
   */
  public function handleOffsetDrag():Void
  {
    // NoteStyle dragging takes priority when a NoteStyle is selected.
    if (handleNoteStyleOffsetDrag()) return;

    if (offsetDragStart != null)
    {
      if (FlxG.mouse.pressed && isAnimationTabActive()) updateOffsetDrag();
      else
        endOffsetDrag();
      return;
    }

    if (!FlxG.mouse.justPressed || !isAnimationTabActive() || assetEditorState.gameCameraShown) return;
    if (FlxG.keys.pressed.SHIFT || InputUtil.pressedControlOrCommand()) return;
    // A double click selects the object underneath instead.
    if (assetEditorState.isDoubleClick) return;
    if (assetEditorState.placingCharacterId != null || assetEditorState.isModalDialogOpen) return;
    if (assetEditorState.isCursorOverHaxeUI || !assetEditorState.isCursorInViewport()) return;

    // Only selected characters which use the animation being edited can be grabbed.
    var grabbedObject:Null<AssetEditorObject> = assetEditorState.getSelectedObjectAtPoint(FlxG.mouse.gameX, FlxG.mouse.gameY);
    if (grabbedObject == null) return;
    var grabbed:Null<BaseCharacter> = grabbedObject.character;
    if (grabbed == null || grabbed.characterId != currentCharId) return;

    var data:Null<CharacterData> = editData();
    var anim:Null<AnimationData> = data != null ? getAnimation(data, currentAnimName) : null;
    if (anim == null) return;

    var offsets:Array<Float> = anim.offsets ?? [0, 0];
    offsetDragStartOffsets = [offsets[0], offsets[1]];
    offsetDragStart = FlxG.mouse.getWorldPosition(assetEditorState.camView);
    offsetDragScreenStart.set(FlxG.mouse.gameX, FlxG.mouse.gameY);
    offsetDragMoved = false;
    offsetDragCharacter = grabbed;
    offsetDragBefore = AssetEditorCharacterDataHandler.cloneCharacterData(data, currentCharId);
    offsetDragCharId = currentCharId;
    offsetDragAnimName = currentAnimName;
    assetEditorState.isDraggingOffset = true;
    Screen.instance.setCursor('grabbing');
  }

  /**
   * Drag the selected NoteStyle's preview strumline to edit its offsets.
   * Returns true while a NoteStyle is selected or a NoteStyle drag is active,
   * preventing the character-offset handler from also processing the mouse.
   */
  function handleNoteStyleOffsetDrag():Bool
  {
    if (noteStyleDragStart != null)
    {
      if (FlxG.mouse.pressed) updateNoteStyleOffsetDrag();
      else endNoteStyleOffsetDrag();
      return true;
    }

    var object:Null<AssetEditorObject> = assetEditorState.getSelectedObject();
    if (object == null || object.category != NOTESTYLE || object.noteStyleData == null) return false;

    if (!FlxG.mouse.justPressed || assetEditorState.gameCameraShown || assetEditorState.isDoubleClick) return true;
    if (FlxG.keys.pressed.SHIFT || InputUtil.pressedControlOrCommand()) return true;
    if (assetEditorState.placingCharacterId != null || assetEditorState.isModalDialogOpen) return true;
    if (assetEditorState.isCursorOverHaxeUI || !assetEditorState.isCursorInViewport()) return true;

    var group:FlxSpriteGroup = cast object.sprite;
    var line:Null<FlxSprite> = null;
    // The reference Strumline is first; the editable Strumline is last.
    for (member in group.members)
    {
      if (member != null) line = member;
    }
    if (line == null || !line.visible || !line.exists) return true;

    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(assetEditorState.camView);
    var hit:Bool = mouse.x >= line.x && mouse.x <= line.x + line.width
      && mouse.y >= line.y && mouse.y <= line.y + line.height;
    if (!hit)
    {
      mouse.put();
      return true;
    }

    var effective:Dynamic = getEffectiveNoteStyleAsset(object.noteStyleData, 'noteStrumline');
    noteStyleDragStartOffsets = [noteStyleAssetOffset(effective, 0), noteStyleAssetOffset(effective, 1)];
    noteStyleDragBefore = cast haxe.Json.parse(haxe.Json.stringify(object.noteStyleData));
    noteStyleDragObject = object;
    noteStyleDragLine = line;
    noteStyleDragStartLineX = line.x;
    noteStyleDragStartLineY = line.y;
    noteStyleDragStart = mouse;
    noteStyleDragScreenStart.set(FlxG.mouse.gameX, FlxG.mouse.gameY);
    noteStyleDragMoved = false;
    assetEditorState.isDraggingOffset = true;
    Screen.instance.setCursor('grabbing');
    return true;
  }

  function updateNoteStyleOffsetDrag():Void
  {
    var start:Null<FlxPoint> = noteStyleDragStart;
    var object:Null<AssetEditorObject> = noteStyleDragObject;
    var line:Null<FlxSprite> = noteStyleDragLine;
    if (start == null || object == null || line == null || object.noteStyleData == null)
    {
      endNoteStyleOffsetDrag();
      return;
    }

    if (!noteStyleDragMoved)
    {
      var dxScreen:Float = FlxG.mouse.gameX - noteStyleDragScreenStart.x;
      var dyScreen:Float = FlxG.mouse.gameY - noteStyleDragScreenStart.y;
      if (dxScreen * dxScreen + dyScreen * dyScreen < OFFSET_DRAG_THRESHOLD * OFFSET_DRAG_THRESHOLD) return;
      noteStyleDragMoved = true;
    }

    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(assetEditorState.camView);
    var dx:Float = mouse.x - start.x;
    var dy:Float = mouse.y - start.y;
    mouse.put();

    var newX:Float = Math.round(noteStyleDragStartOffsets[0] + dx);
    var newY:Float = Math.round(noteStyleDragStartOffsets[1] + dy);
    var asset:Dynamic = getOrCreateLocalNoteStyleAsset(object.noteStyleData, 'noteStrumline');
    Reflect.setField(asset, 'offsets', [newX, newY]);

    // Move the live preview relative to the position at the start of the drag.
    line.x = noteStyleDragStartLineX + dx;
    line.y = noteStyleDragStartLineY + dy;

    refreshing = true;
    noteStyleOffsetX.pos = newX;
    noteStyleOffsetY.pos = newY;
    noteStyleJson.text = haxe.Json.stringify(object.noteStyleData, null, '  ');
    refreshing = false;
  }

  function endNoteStyleOffsetDrag():Void
  {
    if (noteStyleDragStart != null) noteStyleDragStart.put();
    var draggedObject:Null<AssetEditorObject> = noteStyleDragObject;
    noteStyleDragStart = null;
    noteStyleDragObject = null;
    noteStyleDragLine = null;
    assetEditorState.isDraggingOffset = false;
    Screen.instance.setCursor('default');

    var before:Null<NoteStyleData> = noteStyleDragBefore;
    if (before != null && draggedObject != null && draggedObject.noteStyleData != null && noteStyleDragMoved)
    {
        var after:NoteStyleData = cast haxe.Json.parse(haxe.Json.stringify(draggedObject.noteStyleData));
        assetEditorState.performCommand(new EditNoteStyleDataCommand(
          draggedObject.id, before, after, 'Drag NoteStyle Strumline Offsets', 'notestyle-offset-noteStrumline'
        ));
        noteStyleStatus.text = 'Strumline offset updated';
        refreshNoteStyleOffsetControls();
    }
    noteStyleDragBefore = null;
    noteStyleDragMoved = false;
  }

  function updateOffsetDrag():Void
  {
    var start:Null<FlxPoint> = offsetDragStart;
    var character:Null<BaseCharacter> = offsetDragCharacter;
    if (start == null || character == null || !character.alive)
    {
      endOffsetDrag();
      return;
    }

    var anim:Null<AnimationData> = getCurrentAnimation();
    if (anim == null)
    {
      endOffsetDrag();
      return;
    }

    if (!offsetDragMoved)
    {
      var dx:Float = FlxG.mouse.gameX - offsetDragScreenStart.x;
      var dy:Float = FlxG.mouse.gameY - offsetDragScreenStart.y;
      if (dx * dx + dy * dy < OFFSET_DRAG_THRESHOLD * OFFSET_DRAG_THRESHOLD) return;
      offsetDragMoved = true;
    }

    // Offsets are subtracted from the position and scaled with the character.
    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(assetEditorState.camView);
    var scaleX:Float = character.scale.x != 0 ? character.scale.x : 1;
    var scaleY:Float = character.scale.y != 0 ? character.scale.y : 1;
    var newOffsets:Array<Float> = [
      Math.round(offsetDragStartOffsets[0] - (mouse.x - start.x) / scaleX),
      Math.round(offsetDragStartOffsets[1] - (mouse.y - start.y) / scaleY)
    ];
    mouse.put();

    var offsets:Array<Float> = anim.offsets ?? [0, 0];
    if (offsets[0] == newOffsets[0] && offsets[1] == newOffsets[1]) return;

    anim.offsets = newOffsets;
    AssetEditorCharacterDataHandler.applyAnimationOffsets(assetEditorState, currentCharId, anim.name, newOffsets);
    showAnimationOffsets(newOffsets);
  }

  function endOffsetDrag():Void
  {
    offsetDragStart?.put();
    offsetDragStart = null;
    offsetDragCharacter = null;
    assetEditorState.isDraggingOffset = false;
    Screen.instance.setCursor('default');

    var before:Null<CharacterData> = offsetDragBefore;
    var charId:Null<String> = offsetDragCharId;
    offsetDragBefore = null;
    offsetDragCharId = null;
    if (before == null || charId == null) return;
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data != null) assetEditorState.performCommand(
      new EditCharacterDataCommand(charId, before, data, 'Drag "$offsetDragAnimName" Offsets', null, offsetDragAnimName)
    );
  }

  // ==============================
  // REFRESH
  // ==============================

  /**
   * Show the character's name and ID, whether it's unsaved, and how many placed characters share it.
   */
  public function updateTitle():Void
  {
    var data:Null<CharacterData> = getCharacterData();
    var unsaved:String = (currentCharId != null && assetEditorState.hasUnsavedChanges(currentCharId)) ? ', unsaved' : '';
    propertiesTitle.text = data != null ? '${data.name.toUpperCase()} (${currentCharId}$unsaved)' : '';

    if (currentCharId == null) return;
    var placed:Int = 0;
    for (object in assetEditorState.placedObjects)
    {
      if (object.alive && object.character?.characterId == currentCharId) placed++;
    }
    propertiesSharedLabel.text = placed > 1 ? 'shared by $placed' : '';
  }

  /**
   * Show a character's data after it changed outside the toolbox.
   * @param animName The animation to show, if it exists.
   */
  public function showCharacterChanges(charId:String, ?animName:String):Void
  {
    if (charId != currentCharId) return;
    if (animName != null) currentAnimName = animName;
    refresh();
  }

  var shownObject:Null<AssetEditorObject> = null;

  function resetPanel():Void
  {
    if (offsetDragStart != null) endOffsetDrag();
    closeAddBox();
    closeNewVariationBox();

    currentCharId = null;
    currentAnimName = null;

    pickerKey = null;
    textures = [];
    texturePrefixes = [];
    refreshing = true;
    animPrefixPicker.dataSource.clear();
    animPrefixPicker.text = PREFIX_PICKER_PROMPT;
    refreshing = false;
    setStatus('', STATUS_DIM_STYLE);
  }

  override public function refresh():Void
  {
    super.refresh();

    var selected:Null<AssetEditorObject> = assetEditorState.getSelectedObject();
    if (selected != shownObject)
    {
      shownObject = selected;
      resetPanel();
    }

    var primary:Null<BaseCharacter> = getPrimaryCharacter();
    var data:Null<CharacterData> = primary != null ? CharacterRegistry.instance.fetchCharacterData(primary.characterId) : null;

    var isNoteStyle:Bool = selected?.category == NOTESTYLE;
    noteStylePanel.hidden = !isNoteStyle;
    if (isNoteStyle && selected.noteStyleData != null)
    {
      noteStyleJson.text = haxe.Json.stringify(selected.noteStyleData, null, '  ');
      noteStyleStatus.text = '';
      refreshNoteStyleOffsetControls();
    }
    var isStage:Bool = selected?.category == STAGE;
    propertiesStageBox.hidden = !isStage;
    if (isStage) refreshStage();

    propertiesEmptyLabel.hidden = data != null || isStage || isNoteStyle;
    propertiesCharacterBox.hidden = data == null;
    closeAddBox();

    if (primary == null || data == null)
    {
      currentCharId = null;
      updatePreview();
      return;
    }

    currentCharId = primary.characterId;
    assetEditorState.onionSkinEnabled = animOnionSkin.selected;

    refreshing = true;
    refreshMetadata(data);
    refreshing = false;

    updateTitle();
    refreshAnimations(data);
  }

  // ==============================
  // STAGE
  // ==============================

  /**
   * The character buttons: opponent, girlfriend, player.
   */
  var stageCharacterButtons:Array<Button> = [];

  function bindStageFields():Void
  {
    stageCharacterButtons = [stageCharacterOpponent, stageCharacterGirlfriend, stageCharacterPlayer];
    for (i => button in stageCharacterButtons) button.onClick = _ -> pickStageCharacter(i);
    stagePlaceCharacters.onClick = _ -> placeStageCharacters();
    stageRemoveCharacters.onClick = _ -> removeStageCharacters();
    stageAddProp.onClick = _ -> assetEditorState.openNewPropDialog();

    for (tree in [characterTree, propTree])
    {
      tree.container = tree == characterTree ? stageCharacterRows : stagePropsRows;
      tree.container.registerEvent(MouseEvent.MOUSE_MOVE, (event:MouseEvent) -> updateTreeHover(tree, event.screenX, event.screenY));
      tree.container.registerEvent(MouseEvent.MOUSE_OUT, _ -> updateTreeHover(tree, null, null));
    }

    stageName.onChange = _ -> editStageData('Rename Stage', 'name', data -> data.name = stageName.text ?? '');
    stageCameraZoom.onChange = function(_)
    {
      showCameraZoom(stageCameraZoom.pos);
      editStageData('Change Camera Zoom', 'cameraZoom', data -> data.cameraZoom = stageCameraZoom.pos);
    };
  }

  function showCameraZoom(zoom:Float):Void
  {
    stageCameraZoomLabel.text = formatSliderValue(zoom);
  }

  /**
   * The character types on a stage, in the order they're listed.
   */
  static final STAGE_CHARACTER_TYPES:Array<CharacterType> = [DAD, GF, BF];

  static final STAGE_CHARACTER_NAMES:Array<String> = ['Opponent', 'Girlfriend', 'Player'];

  /**
   * Change the selected stage's data, then apply it to the stage.
   */
  function editStageData(description:String, mergeKey:Null<String>, change:StageData->Void):Void
  {
    if (refreshing || areFieldsSettling()) return;

    var stage:Null<AssetEditorObject> = getSelectedStage();
    var data:Null<StageData> = getStageData(stage);
    if (stage == null || data == null) return;
    var edited:Null<StageData> = AssetEditorStageHandler.cloneStageData(data, stage.id);
    if (edited == null) return;

    change(edited);
    assetEditorState.performCommand(new EditStageDataCommand(stage, data, edited, description, mergeKey));
  }

  /**
   * Change the stage data of one of the stage's characters.
   * @param index The character's index in `STAGE_CHARACTER_TYPES`.
   * @param property What is changed, for the Edit menu.
   */
  function editStageCharacter(index:Int, property:String, mergeKey:String, change:StageDataCharacter->Void):Void
  {
    var type:CharacterType = STAGE_CHARACTER_TYPES[index];
    editStageData('Change ${STAGE_CHARACTER_NAMES[index]} $property', '$index:$mergeKey', function(data)
    {
      var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, type);
      if (charData != null) change(charData);
    });
  }

  function getSelectedStage():Null<AssetEditorObject>
  {
    var selected:Null<AssetEditorObject> = assetEditorState.getSelectedObject();
    return selected?.category == STAGE ? selected : null;
  }

  static function getStageData(stage:Null<AssetEditorObject>):Null<StageData>
  {
    return stage != null ? (cast stage.sprite : Stage)._data : null;
  }

  /**
   * Open the character menu for one of the stage's characters.
   * @param index The character's index: 0 for the opponent, 1 for the girlfriend, 2 for the player.
   */
  function pickStageCharacter(index:Int):Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null) return;

    var charIds:Array<String> = assetEditorState.getStageCharacterIds(stage.id);
    AssetEditorCharacterSelectorMenu.build(charIds[index], function(charId:String)
    {
      if (charIds[index] == charId) return;
      charIds[index] = charId;
      refreshStage();
      if (assetEditorState.placedObjects.exists(object -> object.character != null && object.parentStage == stage.sprite)) placeStageCharacters();
    });
  }

  /**
   * The Z-Index field of the panel open in the Build tab.
   */
  var buildZIndexStepper:Null<NumberStepper> = null;

  /**
   * The X and Y Position fields of the panel open in the Build tab.
   */
  var buildPositionSteppers:Array<NumberStepper> = [];

  /**
   * Move the selected prop or stage character with the arrow keys.
   */
  public function handleBuildKeybinds():Void
  {
    if (!isBuildTabActive() || assetEditorState.isTextInputFocused || assetEditorState.isModalDialogOpen) return;
    if (isPropAnimationPreviewActive())
    {
      handlePropAnimationKeybinds();
      return;
    }

    var keys = FlxG.keys;
    var step:Float = InputUtil.pressedControlOrCommand() ? 1 : (keys.pressed.SHIFT ? 10 : 5);
    if (keys.justPressed.RIGHT) nudgeBuildPosition(step, 0);
    else if (keys.justPressed.LEFT) nudgeBuildPosition(-step, 0);
    else if (keys.justPressed.DOWN) nudgeBuildPosition(0, step);
    else if (keys.justPressed.UP) nudgeBuildPosition(0, -step);
  }

  /**
   * Move the selected prop or stage character.
   */
  function nudgeBuildPosition(x:Float, y:Float):Void
  {
    var position:Array<Float>;
    if (selectedPropIndex >= 0)
    {
      var prop:Null<StageDataProp> = getLiveProp(selectedPropIndex);
      if (prop == null) return;
      position = [prop.position[0] + x, prop.position[1] + y];
      editStageProp(selectedPropIndex, 'Position', 'position', p -> p.position = position);
    }
    else if (selectedBuildCharacter >= 0)
    {
      var data:Null<StageData> = getStageData(getSelectedStage());
      var charData:Null<StageDataCharacter> = data != null ? AssetEditorStageHandler.getStageCharacterData(data, STAGE_CHARACTER_TYPES[selectedBuildCharacter]) : null;
      if (charData == null) return;
      var current:Array<Float> = charData.position ?? [0, 0];
      position = [current[0] + x, current[1] + y];
      editStageCharacter(selectedBuildCharacter, 'Position', 'position', d -> d.position = position);
    }
    else
      return;

    if (buildPositionSteppers.length < 2 || buildPositionSteppers[0].parentComponent == null) return;
    withoutEdits(function()
    {
      buildPositionSteppers[0].pos = position[0];
      buildPositionSteppers[1].pos = position[1];
    });
  }

  function trackBuildPosition(row:HBox):HBox
  {
    buildPositionSteppers = row.findComponents(null, NumberStepper, 1);
    return row;
  }

  /**
   * Move the selected prop or stage character up or down in the Z-Index.
   */
  public function nudgeBuildZIndex(delta:Int):Void
  {
    if (!isBuildTabActive() || delta == 0) return;

    var value:Int;
    if (selectedPropIndex >= 0)
    {
      var prop:Null<StageDataProp> = getLiveProp(selectedPropIndex);
      if (prop == null) return;
      value = (prop.zIndex ?? 0) + delta;
      editStageProp(selectedPropIndex, 'Z-Index', 'zIndex', p -> p.zIndex = value);
    }
    else if (selectedBuildCharacter >= 0)
    {
      var data:Null<StageData> = getStageData(getSelectedStage());
      var charData:Null<StageDataCharacter> = data != null ? AssetEditorStageHandler.getStageCharacterData(data, STAGE_CHARACTER_TYPES[selectedBuildCharacter]) : null;
      if (charData == null) return;
      value = (charData.zIndex ?? 0) + delta;
      editStageCharacter(selectedBuildCharacter, 'Z-Index', 'zIndex', d -> d.zIndex = value);
    }
    else
      return;

    var stepper:Null<NumberStepper> = buildZIndexStepper;
    if (stepper != null && stepper.parentComponent != null) stepper.pos = value;
  }

  /**
   * The opacity of a hidden or locked prop's row.
   */
  static final HIDDEN_PROP_OPACITY:Float = 0.55;

  /**
   * How far a pasted prop is moved from the copied one.
   */
  static final PASTE_OFFSET:Float = 32;

  /**
   * Open the context menu of a prop.
   */
  public function openPropContextMenu(index:Int, screenX:Float, screenY:Float):Void
  {
    if (getLiveProp(index) == null) return;

    var menu:Menu = makeContextMenu(screenX, screenY);
    if (isPropLocked(index))
    {
      addContextMenuItem(menu, 'Unlock', () -> setPropLocked(index, false));
      Screen.instance.addComponent(menu);
      return;
    }
    addContextMenuItem(menu, 'Copy', () -> copyProp(index));
    addContextMenuItem(menu, 'Paste', pasteProp, assetEditorState.copiedStageProp == null);
    addContextMenuItem(menu, isPropShown(index) ? 'Hide' : 'Show', () -> togglePropShown(index));
    addContextMenuItem(menu, 'Lock', () -> setPropLocked(index, true));
    addContextMenuItem(menu, 'Delete', () -> removeStageProp(index));
    Screen.instance.addComponent(menu);
  }

  /**
   * Open the paste menu when the Build tab is right-clicked outside a row.
   */
  function onBuildTabRightClick(event:MouseEvent):Void
  {
    if (!isBuildTabActive()) return;
    for (row in propTree.rowsByKey)
    {
      if (row.hitTest(event.screenX, event.screenY)) return;
    }

    var menu:Menu = makeContextMenu(event.screenX, event.screenY);
    addContextMenuItem(menu, 'Paste', pasteProp, assetEditorState.copiedStageProp == null);
    Screen.instance.addComponent(menu);
  }

  static function makeContextMenu(screenX:Float, screenY:Float):Menu
  {
    var menu:Menu = new Menu();
    menu.left = screenX;
    menu.top = screenY;
    return menu;
  }

  static function addContextMenuItem(menu:Menu, text:String, onSelect:Void->Void, disabled:Bool = false):Void
  {
    var item:MenuItem = new MenuItem();
    item.text = text;
    item.disabled = disabled;
    // Later, to let the menu close first.
    item.onClick = _ -> Toolkit.callLater(onSelect);
    menu.addComponent(item);
  }

  function copyProp(index:Int):Void
  {
    var prop:Null<StageDataProp> = getLiveProp(index);
    if (prop != null) assetEditorState.copiedStageProp = EditStagePropCommand.copyProp(prop);
  }

  /**
   * Add a copy of the copied prop to the stage.
   */
  public function pasteProp():Void
  {
    var copied:Null<StageDataProp> = assetEditorState.copiedStageProp;
    if (copied == null || getSelectedStage() == null) return;

    var prop:StageDataProp = EditStagePropCommand.copyProp(copied);
    prop.position = [prop.position[0] + PASTE_OFFSET, prop.position[1] + PASTE_OFFSET];
    // Scripts find props by name, so the copy gets its own.
    if (hasPropName(prop)) prop.name = '${prop.name}-copy';
    AssetEditorStageHandler.requestAddProp(assetEditorState, prop, true);
  }

  function getPropSprite(index:Int):Null<StageProp>
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    return stage != null ? (cast stage.sprite : Stage).dataPropSprites[index] : null;
  }

  function isPropShown(index:Int):Bool
  {
    return getPropSprite(index)?.visible ?? true;
  }

  /**
   * Hide or show a prop in the editor. This isn't saved.
   */
  function togglePropShown(index:Int):Void
  {
    var sprite:Null<StageProp> = getPropSprite(index);
    if (sprite != null) assetEditorState.performCommand(new SetPropShownCommand(sprite, !sprite.visible));
  }

  function isPropLocked(index:Int):Bool
  {
    var sprite:Null<StageProp> = getPropSprite(index);
    return sprite != null && assetEditorState.lockedProps.contains(sprite);
  }

  /**
   * Lock or unlock a prop.
   */
  function setPropLocked(index:Int, locked:Bool):Void
  {
    var sprite:Null<StageProp> = getPropSprite(index);
    if (sprite != null && isPropLocked(index) != locked) assetEditorState.performCommand(new SetPropLockedCommand(sprite, locked));
  }

  /**
   * Deselect a prop which was just locked, and refresh.
   */
  public function onPropLockChanged(sprite:StageProp):Void
  {
    if (selectedPropIndex >= 0 && getPropSprite(selectedPropIndex) == sprite && assetEditorState.lockedProps.contains(sprite)) selectProp(-1, false);
    refresh();
  }

  /**
   * Take the prop selected in the Build tab off the stage.
   */
  public function deleteSelectedProp():Void
  {
    if (selectedPropIndex >= 0) removeStageProp(selectedPropIndex);
  }

  /**
   * Take a prop off the selected stage.
   */
  function removeStageProp(index:Int):Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null) return;
    assetEditorState.performCommand(new RemoveStagePropCommand(stage, index));
  }

  /**
   * Show the props again after one was added or taken off. Nothing stays selected.
   */
  public function onStagePropsChanged():Void
  {
    selectedPropIndex = -1;
    propAnimationSelection.clear();
    refresh();
  }

  /**
   * Take every character off the selected stage.
   */
  function removeStageCharacters():Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null) return;
    var stageSprite:Stage = cast stage.sprite;
    var characters:Array<AssetEditorObject> = assetEditorState.placedObjects.filter(object -> object.character != null && object.parentStage == stageSprite);
    if (characters.length > 0) assetEditorState.performCommand(new RemoveObjectsCommand(characters));
  }

  function placeStageCharacters():Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null) return;

    var charIds:Array<String> = assetEditorState.getStageCharacterIds(stage.id).copy();
    var assetPaths:Array<AssetPath> = [];
    for (charId in charIds)
    {
      if (charId.length > 0) assetPaths = assetPaths.concat(AssetEditorLoadingHandler.queryAssets(type -> CharacterRegistry.instance.queryAssets(type, charId)));
    }
    AssetEditorLoadingHandler.loadAssets(assetEditorState, assetPaths, function()
    {
      if (stage.alive) assetEditorState.performCommand(new PlaceStageCharactersCommand(stage, charIds));
    });
  }

  /**
   * The stage the trees were last filled from.
   */
  var treeStageId:Null<String> = null;

  /**
   * The stage data the trees were built from.
   */
  var treeStageData:Null<StageData> = null;

  function refreshStage():Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null) return;

    if (stage.id != treeStageId)
    {
      treeStageId = stage.id;
      characterTree.expanded.clear();
      propTree.expanded.clear();
      selectedPropIndex = -1;
      selectedBuildCharacter = -1;
    }

    propertiesStageTitle.text = '${AssetEditorStageHandler.getStageName(stage.id).toUpperCase()} (${stage.id})';

    var charIds:Array<String> = assetEditorState.getStageCharacterIds(stage.id);
    for (i => button in stageCharacterButtons) showCharacterOnButton(button, charIds[i] ?? '');

    var data:Null<StageData> = getStageData(stage);
    if (data == null) return;

    // The rows hold on to the data they were built from.
    if (data != treeStageData)
    {
      treeStageData = data;
      characterTree.rowsSignature = '';
      propTree.rowsSignature = '';
    }

    withoutEdits(function()
    {
      stageName.text = data.name;
      stageCameraZoom.pos = data.cameraZoom ?? 1.0;
      showCameraZoom(data.cameraZoom ?? 1.0);
    });

    updateStageCharacters(data);
    updateStageProps(data);
  }

  /**
   * Update a tree's rows if the data changed, or rebuild it if the rows are out of date.
   * @param rowsSignature Describes the rows. When it changes, the tree is rebuilt with `rebuild`.
   */
  function updateTree(tree:AssetEditorTreeList, rowsSignature:String, rebuild:Void->Void):Void
  {
    if (tree.container == null) return;
    if (rowsSignature != tree.rowsSignature)
    {
      rebuild();
      return;
    }
    var getSignature:Null<Int->String> = tree.panelSignature;
    if (getSignature == null) return;
    for (key in [for (key in tree.panels.keys()) key])
    {
      if (getSignature(key) == tree.panelSignatures.get(key)) continue;
      setTreeRowOpen(tree, key, false);
      setTreeRowOpen(tree, key, true);
    }
  }

  /**
   * Remember what a panel showed when it was built.
   */
  static function recordTreePanel(tree:AssetEditorTreeList, key:Int):Void
  {
    var getSignature:Null<Int->String> = tree.panelSignature;
    if (getSignature != null) tree.panelSignatures.set(key, getSignature(key));
  }

  function getStageCharactersSignature(data:StageData):String
  {
    var present:Array<Int> = [
      for (i => type in STAGE_CHARACTER_TYPES)
        if (AssetEditorStageHandler.getStageCharacterData(data, type) != null) i
    ];
    return '$treeStageId|${present.join(',')}';
  }

  function updateStageCharacters(data:StageData):Void
  {
    updateTree(characterTree, getStageCharactersSignature(data), () -> refreshStageCharacters(data));
  }

  function getStagePropsSignature(data:StageData):String
  {
    var parts:Array<String> = [treeStageId ?? ''];
    for (i => prop in data.props) parts.push('$i:${getPropName(prop)}:${hasPropName(prop)}:${isPropLocked(i)}:${isPropShown(i)}');
    for (i => type in STAGE_CHARACTER_TYPES)
    {
      if (AssetEditorStageHandler.getStageCharacterData(data, type) != null) parts.push('c$i');
    }
    return parts.join('|');
  }

  function updateStageProps(data:StageData):Void
  {
    var signature:String = getStagePropsSignature(data);
    if (signature != propTree.rowsSignature)
    {
      refreshStageProps(data);
      return;
    }
    stagePropsCount.text = '${data.props.length} prop${data.props.length == 1 ? '' : 's'}';
    if (selectedPropIndex >= data.props.length || (selectedPropIndex >= 0 && isPropLocked(selectedPropIndex))) selectedPropIndex = -1;
    setTreeSelection(propTree, getBuildTreeKey());
    sortStageProps();
    updateTree(propTree, signature, () -> refreshStageProps(data));
  }

  /**
   * What a Build tree panel shows, to tell when it needs rebuilding.
   */
  function getBuildPanelSignature(key:Int):String
  {
    if (key >= 0) return Std.string(getLiveProp(key));
    return Std.string(getLiveStageCharacter(-1 - key));
  }

  // ==============================
  // TREES
  // ==============================
  static final TREE_ROW_STYLE:String = 'padding: 4px; background-opacity: 0;';
  static final TREE_PANEL_STYLE:String = 'padding: 4px; padding-left: 26px; padding-bottom: 8px; spacing: 6px; background-opacity: 0;';
  static final TREE_HOVER_STYLE:String = 'background-color: #888888; background-opacity: 0.2;';
  static final TREE_SELECTED_STYLE:String = 'background-color: #3D7BD9; background-opacity: 0.4;';
  static final TREE_DIM_STYLE:String = 'color: #888888;';
  static final TREE_EXPANDED_ICON:String = 'haxeui-core/styles/shared/expanded-blue.png';
  static final TREE_COLLAPSED_ICON:String = 'haxeui-core/styles/shared/collapsed-blue.png';

  /**
   * The tree of the stage's characters.
   */
  var characterTree:AssetEditorTreeList = new AssetEditorTreeList();

  /**
   * The tree of the stage's props, in the Build tab.
   */
  var propTree:AssetEditorTreeList = new AssetEditorTreeList();

  /**
   * Add a row to a tree, which opens and closes the panel below it when clicked.
   * @param key Which entry the row is.
   * @param buildPanel Makes the panel shown below the row while it's open.
   * @param detail Dim text on the right of the row.
   * @param onRowClick Called when the row is clicked, instead of opening or closing it.
   * @param onRemove If given, the row gets a remove button.
   * @return The row's label.
   */
  function addTreeRow(tree:AssetEditorTreeList, key:Int, text:String, dim:Bool, buildPanel:Void->VBox, rebuild:Void->Void, ?detail:String,
      ?onRowClick:Void->Void, ?onRemove:Void->Void):Label
  {
    var selected:Bool = tree.selectedKey == key;
    var expanded:Bool = selected || tree.expanded.exists(key);

    var row:HBox = new HBox();
    row.percentWidth = 100;
    if (selected) tree.selected = row;
    tree.rowsByKey.set(key, row);
    row.styleString = getTreeRowStyle(tree, row, false);

    var icon:Image = new Image();
    icon.resource = expanded ? TREE_EXPANDED_ICON : TREE_COLLAPSED_ICON;
    icon.verticalAlign = 'center';
    row.addComponent(icon);
    tree.icons.set(key, icon);
    tree.panelBuilders.set(key, buildPanel);

    var label:Label = new Label();
    label.text = text;
    if (dim) label.styleString = TREE_DIM_STYLE;
    label.percentWidth = 100;
    row.addComponent(label);

    if (detail != null)
    {
      var detailLabel:Label = makeDimLabel(detail);
      tree.details.set(key, detailLabel);
      row.addComponent(detailLabel);
    }

    var removeButton:Null<Button> = null;
    if (onRemove != null)
    {
      removeButton = makeTextButton('-', 'Remove it.');
      removeButton.verticalAlign = 'center';
      removeButton.onClick = _ -> Toolkit.callLater(onRemove);
      row.addComponent(removeButton);
    }

    row.onClick = function(event:MouseEvent)
    {
      if (removeButton != null && removeButton.hitTest(event.screenX, event.screenY)) return;
      if (onRowClick != null)
      {
        onRowClick();
        return;
      }
      if (tree.expanded.exists(key)) tree.expanded.remove(key);
      else
        tree.expanded.set(key, true);
      rebuild();
    };

    tree.rows.push(row);
    tree.container.addComponent(row);
    if (expanded)
    {
      var panel:VBox = buildPanel();
      tree.container.addComponent(panel);
      tree.panels.set(key, panel);
      recordTreePanel(tree, key);
    }
    return label;
  }

  /**
   * Change a tree's selected row, opening it and closing the one before.
   */
  function setTreeSelection(tree:AssetEditorTreeList, key:Null<Int>):Void
  {
    if (tree.selectedKey == key) return;
    var oldKey:Null<Int> = tree.selectedKey;
    tree.selectedKey = key;
    tree.selected = null;

    if (oldKey != null)
    {
      var oldRow:Null<HBox> = tree.rowsByKey.get(oldKey);
      if (oldRow != null) oldRow.styleString = getTreeRowStyle(tree, oldRow, oldRow == tree.hovered);
      if (!tree.expanded.exists(oldKey)) setTreeRowOpen(tree, oldKey, false);
    }
    if (key != null)
    {
      var row:Null<HBox> = tree.rowsByKey.get(key);
      if (row == null) return;
      tree.selected = row;
      row.styleString = getTreeRowStyle(tree, row, false);
      setTreeRowOpen(tree, key, true);
    }
  }

  function setTreeRowOpen(tree:AssetEditorTreeList, key:Int, open:Bool):Void
  {
    var container:Null<VBox> = tree.container;
    var row:Null<HBox> = tree.rowsByKey.get(key);
    if (container == null || row == null) return;

    var icon:Null<Image> = tree.icons.get(key);
    if (icon != null) icon.resource = open ? TREE_EXPANDED_ICON : TREE_COLLAPSED_ICON;

    var panel:Null<VBox> = tree.panels.get(key);
    if (!open)
    {
      if (panel != null) container.removeComponent(panel, true);
      tree.panels.remove(key);
      tree.panelSignatures.remove(key);
      return;
    }
    if (panel != null) return;
    var buildPanel:Null<Void->VBox> = tree.panelBuilders.get(key);
    if (buildPanel == null) return;
    panel = buildPanel();
    container.addComponentAt(panel, container.getComponentIndex(row) + 1);
    tree.panels.set(key, panel);
    recordTreePanel(tree, key);
  }

  function clearTree(tree:AssetEditorTreeList):Void
  {
    tree.container.removeAllComponents();
    tree.rows = [];
    tree.rowsByKey.clear();
    tree.icons.clear();
    tree.details.clear();
    tree.panels.clear();
    tree.panelSignatures.clear();
    tree.panelBuilders.clear();
    tree.hovered = null;
    tree.selected = null;
  }

  static function getTreeRowStyle(tree:AssetEditorTreeList, row:HBox, hovered:Bool):String
  {
    if (row == tree.selected) return TREE_ROW_STYLE + TREE_SELECTED_STYLE;
    return hovered ? TREE_ROW_STYLE + TREE_HOVER_STYLE : TREE_ROW_STYLE;
  }

  function updateTreeHover(tree:AssetEditorTreeList, screenX:Null<Float>, screenY:Null<Float>):Void
  {
    var target:Null<HBox> = null;
    if (screenX != null) for (row in tree.rows)
    {
      if (row.hitTest(screenX, screenY))
      {
        target = row;
        break;
      }
    }
    if (target == tree.hovered) return;

    if (tree.hovered != null) tree.hovered.styleString = getTreeRowStyle(tree, tree.hovered, false);
    if (target != null) target.styleString = getTreeRowStyle(tree, target, true);
    tree.hovered = target;
  }

  static var lastFieldsMade:Float = 0;

  static final FIELD_SETTLE_TIME:Float = 0.15;
  static function markFieldsMade():Void
  {
    lastFieldsMade = haxe.Timer.stamp();
  }

  static function areFieldsSettling():Bool
  {
    return haxe.Timer.stamp() - lastFieldsMade < FIELD_SETTLE_TIME;
  }

  static function makeTreePanel():VBox
  {
    markFieldsMade();
    var panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.styleString = TREE_PANEL_STYLE;
    return panel;
  }

  // ==============================
  // STAGE CHARACTERS
  // ==============================

  /**
   * List the stage's characters.
   */
  function refreshStageCharacters(data:StageData):Void
  {
    clearTree(characterTree);
    characterTree.panelSignature = key -> Std.string(getLiveStageCharacter(key));
    characterTree.rowsSignature = getStageCharactersSignature(data);
    for (i => type in STAGE_CHARACTER_TYPES)
    {
      var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, type);
      if (charData == null) continue;
      addTreeRow(characterTree, i, STAGE_CHARACTER_NAMES[i], false, () -> buildStageCharacterPanel(i, getLiveStageCharacter(i) ?? charData),
        () -> refreshStageCharacters(data));
    }
  }

  /**
   * The fields for where the stage puts one of its characters.
   */
  function buildStageCharacterPanel(index:Int, charData:StageDataCharacter):VBox
  {
    var panel:VBox = makeTreePanel();

    panel.addComponent(trackBuildPosition(makeXYRow('Position', charData.position ?? [0, 0], 1, -99999, 99999, 0,
      (x, y) -> editStageCharacter(index, 'Position', 'position', d -> d.position = [x, y]), 'Where the character\'s feet are.')));

    var zIndex:NumberStepper = makeStepper(charData.zIndex ?? 0, 1, -99999, 99999);
    buildZIndexStepper = zIndex;
    zIndex.onChange = _ -> editStageCharacter(index, 'Z-Index', 'zIndex', d -> d.zIndex = Std.int(zIndex.pos));
    zIndex.tooltip = 'Higher z-indexes are drawn in front of the stage\'s props.';
    panel.addComponent(makeFieldRow('Z-Index', [zIndex]));

    var scale:Slider = makeSlider(charData.scale ?? 1.0, 0.05, 0.1, 3, 2);
    var scaleLabel:Label = makeSliderLabel(scale.pos);
    scale.onChange = function(_)
    {
      scaleLabel.text = formatSliderValue(scale.pos);
      editStageCharacter(index, 'Scale', 'scale', d -> d.scale = scale.pos);
    };
    scale.tooltip = 'Scales the character, on top of its own scale.';
    panel.addComponent(makeFieldRow('Scale', [scale, scaleLabel]));

    var cameraOffsets:Array<Float> = charData.cameraOffsets ?? AssetEditorStageHandler.getDefaultCameraOffsets(STAGE_CHARACTER_TYPES[index]);
    panel.addComponent(makeXYRow('Camera offsets', cameraOffsets, 1, -9999, 9999, 0,
      (x, y) -> editStageCharacter(index, 'Camera Offsets', 'cameraOffsets', d -> d.cameraOffsets = [x, y])));

    panel.addComponent(makeXYRow('Scroll', charData.scroll ?? [1, 1], 0.05, -100, 100, 2,
      (x, y) -> editStageCharacter(index, 'Scroll', 'scroll', d -> d.scroll = [x, y])));

    var alpha:Slider = makeSlider(charData.alpha ?? 1.0, 0.05, 0, 1, 2);
    var alphaLabel:Label = makeSliderLabel(alpha.pos);
    alpha.onChange = function(_)
    {
      alphaLabel.text = formatSliderValue(alpha.pos);
      editStageCharacter(index, 'Alpha', 'alpha', d -> d.alpha = alpha.pos);
    };
    panel.addComponent(makeFieldRow('Alpha', [alpha, alphaLabel]));

    var angle:NumberStepper = makeStepper(charData.angle ?? 0.0, 1, -360, 360);
    angle.onChange = _ -> editStageCharacter(index, 'Angle', 'angle', d -> d.angle = angle.pos);
    panel.addComponent(makeFieldRow('Angle', [angle]));

    return panel;
  }

  /**
   * A number stepper. Its value is set before anything listens to it.
   */
  static function makeStepper(value:Float, step:Float, min:Float, max:Float, precision:Int = 0):NumberStepper
  {
    var stepper:NumberStepper = new NumberStepper();
    stepper.step = step;
    stepper.min = min;
    stepper.max = max;
    stepper.precision = precision;
    stepper.pos = value;
    return stepper;
  }

  /**
   * A compact slider. Its value is set before anything listens to it.
   */
  static function makeSlider(value:Float, step:Float, min:Float, max:Float, precision:Int = 0):Slider
  {
    var slider:Slider = new HorizontalSlider();
    slider.styleNames = 'compact';
    slider.step = step;
    slider.min = min;
    slider.max = max;
    slider.precision = precision;
    slider.pos = value;
    slider.verticalAlign = 'center';
    return slider;
  }

  static function makeSliderLabel(value:Float):Label
  {
    var label:Label = new Label();
    label.text = formatSliderValue(value);
    label.width = SLIDER_LABEL_WIDTH;
    label.verticalAlign = 'center';
    label.styleString = 'text-align: right;';
    return label;
  }

  static final SLIDER_LABEL_WIDTH:Float = 48;

  static function formatSliderValue(value:Float):String
  {
    return '${FlxMath.roundDecimal(value, 2)}x';
  }

  /**
   * A labelled row of fields.
   */
  static function makeFieldRow(text:String, fields:Array<Component>):HBox
  {
    var row:HBox = new HBox();
    row.percentWidth = 100;

    var label:Label = new Label();
    label.text = text;
    label.width = 100;
    label.verticalAlign = 'center';
    row.addComponent(label);

    var sharedFields:Int = fields.filter(field -> !Std.isOfType(field, Label)).length;
    for (field in fields)
    {
      if (!Std.isOfType(field, Label)) field.percentWidth = 100 / sharedFields;
      row.addComponent(field);
    }
    return row;
  }

  /**
   * A labelled row of two steppers.
   */
  static function makeXYRow(text:String, values:Array<Float>, step:Float, min:Float, max:Float, precision:Int, onChange:Float->Float->Void,
      ?tooltip:String):HBox
  {
    var x:NumberStepper = makeStepper(values[0], step, min, max, precision);
    var y:NumberStepper = makeStepper(values[1], step, min, max, precision);
    var update = _ -> onChange(x.pos, y.pos);
    x.onChange = update;
    y.onChange = update;
    if (tooltip != null) x.tooltip = y.tooltip = tooltip;
    return makeFieldRow(text, [x, y]);
  }

  static function makeHBox(components:Array<Component>):HBox
  {
    var box:HBox = new HBox();
    box.percentWidth = 100;
    for (component in components) box.addComponent(component);
    return box;
  }

  static function makeDimLabel(text:String):Label
  {
    var label:Label = new Label();
    label.text = text;
    label.styleString = TREE_DIM_STYLE;
    label.verticalAlign = 'center';
    return label;
  }

  static function makeTextButton(text:String, tooltip:String):Button
  {
    var button:Button = new Button();
    button.text = text;
    button.tooltip = tooltip;
    return button;
  }

  // ==============================
  // STAGE PROPS
  // ==============================

  /**
   * The blend modes a prop can use, as written in stage data.
   */
  static final PROP_BLEND_MODES:Array<String> = [
    '', 'add', 'multiply', 'screen', 'overlay', 'darken', 'lighten', 'difference', 'subtract', 'invert', 'hardlight', 'alpha', 'erase'
  ];


  /**
   * The rows of the Build tree in order, frontmost first.
   */
  function getBuildTreeOrder(data:StageData):Array<BuildTreeEntry>
  {
    // On the same z-index, later additions draw on top, and characters are added after props.
    var entries:Array<BuildTreeEntry> = [];
    for (i => prop in data.props)
    {
      var z:Int = prop.zIndex ?? 0;
      entries.push({key: i, z: z, order: i, detail: '${isPropLocked(i) ? 'Locked  ' : ''}${getPropKind(prop)}  z$z', propIndex: i});
    }
    for (i => type in STAGE_CHARACTER_TYPES)
    {
      var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, type);
      if (charData == null) continue;
      var z:Int = charData.zIndex ?? 0;
      entries.push({key: getCharacterTreeKey(i), z: z, order: data.props.length + i, detail: 'Character  z$z', charIndex: i});
    }
    haxe.ds.ArraySort.sort(entries, (a, b) -> a.z != b.z ? b.z - a.z : b.order - a.order);
    return entries;
  }

  /**
   * Put the Build tree back in order after a z-index changed.
   */
  public function sortStageProps():Void
  {
    var data:Null<StageData> = getStageData(getSelectedStage());
    var container:Null<VBox> = propTree.container;
    if (data == null || container == null) return;

    var index:Int = 0;
    for (entry in getBuildTreeOrder(data))
    {
      var row:Null<HBox> = propTree.rowsByKey.get(entry.key);
      if (row == null)
      {
        // Something was added or taken off. Rebuild the tree.
        refreshStageProps(data);
        return;
      }
      var detail:Null<Label> = propTree.details.get(entry.key);
      if (detail != null && detail.text != entry.detail) detail.text = entry.detail;
      moveTreeComponent(container, row, index++);
      var panel:Null<VBox> = propTree.panels.get(entry.key);
      if (panel != null) moveTreeComponent(container, panel, index++);
    }
  }

  static function moveTreeComponent(container:VBox, component:Component, index:Int):Void
  {
    if (container.getComponentIndex(component) != index) container.setComponentIndex(component, index);
  }

  function addStageCharacterRow(data:StageData, i:Int):Void
  {
    var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, STAGE_CHARACTER_TYPES[i]);
    if (charData == null) return;
    var fallback:StageDataCharacter = charData;
    var key:Int = getCharacterTreeKey(i);
    addTreeRow(propTree, key, STAGE_CHARACTER_NAMES[i], false, () -> buildStageCharacterPanel(i, getLiveStageCharacter(i) ?? fallback),
      () -> refreshStageProps(data), 'Character  z${charData.zIndex ?? 0}', () -> if (!propRowDragged) selectBuildCharacter(i == selectedBuildCharacter ? -1 : i, false));
    var row:Null<HBox> = propTree.rowsByKey.get(key);
    if (row != null) row.registerEvent(MouseEvent.MOUSE_DOWN, (event:MouseEvent) -> startPropRowDrag(key, event.screenY));
  }

  function refreshStageProps(data:StageData):Void
  {
    stagePropsCount.text = '${data.props.length} prop${data.props.length == 1 ? '' : 's'}';

    if (selectedPropIndex >= data.props.length || (selectedPropIndex >= 0 && isPropLocked(selectedPropIndex))) selectedPropIndex = -1;
    propTree.selectedKey = getBuildTreeKey();

    clearTree(propTree);
    propTree.panelSignature = getBuildPanelSignature;
    propTree.rowsSignature = getStagePropsSignature(data);
    for (entry in getBuildTreeOrder(data))
    {
      var charIndex:Null<Int> = entry.charIndex;
      if (charIndex != null)
      {
        addStageCharacterRow(data, charIndex);
        continue;
      }
      var i:Int = entry.propIndex ?? 0;
      var prop:StageDataProp = data.props[i];
      var label:Null<Label> = null;
      var locked:Bool = isPropLocked(i);
      label = addTreeRow(propTree, i, getPropName(prop), !hasPropName(prop), () -> buildPropPanel(i, getLiveProp(i) ?? prop, () -> label), () -> refreshStageProps(data),
        '${locked ? 'Locked  ' : ''}${getPropKind(prop)}  z${prop.zIndex ?? 0}', locked ? (() -> {}) : (() -> if (!propRowDragged) selectProp(i == selectedPropIndex ? -1 : i, false)),
        locked ? null : (() -> removeStageProp(i)));

      var row:Null<HBox> = propTree.rowsByKey.get(i);
      if (row == null) continue;
      if (!isPropShown(i) || locked) row.opacity = HIDDEN_PROP_OPACITY;
      if (!locked) row.registerEvent(MouseEvent.MOUSE_DOWN, (event:MouseEvent) -> startPropRowDrag(i, event.screenY));
      row.registerEvent(MouseEvent.RIGHT_CLICK, (event:MouseEvent) -> openPropContextMenu(i, event.screenX, event.screenY));
    }
  }

  // ==============================
  // PROP ROW DRAGGING
  // ==============================

  /**
   * How far the mouse moves before a prop row starts dragging, in pixels.
   */
  static final PROP_ROW_DRAG_THRESHOLD:Float = 4;

  /**
   * The Build tree key of the row being dragged, or `null` for none.
   */
  var propRowDragKey:Null<Int> = null;

  var propRowDragStartY:Float = 0;

  /**
   * Whether the dragged row moved far enough to count as a drag, so letting go doesn't select it.
   */
  var propRowDragged:Bool = false;

  /**
   * The line showing where the dragged row will go.
   */
  var propRowDropLine:Null<Component> = null;

  function startPropRowDrag(key:Int, screenY:Float):Void
  {
    if (propRowDragKey != null) return;
    propRowDragKey = key;
    propRowDragStartY = screenY;
    propRowDragged = false;
    Screen.instance.registerEvent(MouseEvent.MOUSE_MOVE, onPropRowDragMove);
    Screen.instance.registerEvent(MouseEvent.MOUSE_UP, onPropRowDragEnd);
  }

  function onPropRowDragMove(event:MouseEvent):Void
  {
    if (!propRowDragged && Math.abs(event.screenY - propRowDragStartY) < PROP_ROW_DRAG_THRESHOLD) return;
    propRowDragged = true;
    showPropRowDropLine(getPropRowDropSlot(event.screenY));
  }

  function onPropRowDragEnd(event:MouseEvent):Void
  {
    Screen.instance.unregisterEvent(MouseEvent.MOUSE_MOVE, onPropRowDragMove);
    Screen.instance.unregisterEvent(MouseEvent.MOUSE_UP, onPropRowDragEnd);
    removePropRowDropLine();

    var key:Null<Int> = propRowDragKey;
    propRowDragKey = null;
    if (propRowDragged && key != null) moveRowInTree(key, getPropRowDropSlot(event.screenY));
    Toolkit.callLater(() -> propRowDragged = false);
  }

  /**
   * The Build tree's entries without the dragged row, frontmost first.
   */
  function getPropRowDragOthers():Array<BuildTreeEntry>
  {
    var data:Null<StageData> = getStageData(getSelectedStage());
    if (data == null) return [];
    return [for (entry in getBuildTreeOrder(data)) if (entry.key != propRowDragKey) entry];
  }

  /**
   * Where among the other rows the dragged row would go, from the top.
   */
  function getPropRowDropSlot(screenY:Float):Int
  {
    var slot:Int = 0;
    for (entry in getPropRowDragOthers())
    {
      var row:Null<HBox> = propTree.rowsByKey.get(entry.key);
      if (row == null || screenY < row.screenTop + row.height / 2) break;
      slot++;
    }
    return slot;
  }

  function showPropRowDropLine(slot:Int):Void
  {
    var container:Null<VBox> = propTree.container;
    if (container == null) return;
    var line:Null<Component> = propRowDropLine;
    if (line == null)
    {
      var box:Box = new Box();
      box.percentWidth = 100;
      box.height = 2;
      box.styleString = 'background-color: #8FB8F0;';
      propRowDropLine = line = box;
    }
    else if (line.parentComponent != null) container.removeComponent(line, false);

    var others:Array<BuildTreeEntry> = getPropRowDragOthers();
    var below:Null<HBox> = slot < others.length ? propTree.rowsByKey.get(others[slot].key) : null;
    if (below != null) container.addComponentAt(line, container.getComponentIndex(below));
    else
      container.addComponent(line);
  }

  function removePropRowDropLine():Void
  {
    var line:Null<Component> = propRowDropLine;
    if (line != null && line.parentComponent != null) line.parentComponent.removeComponent(line);
    propRowDropLine = null;
  }

  /**
   * Move a prop or character in the Build tree, changing its z-index and the z-indexes of the props and characters around it.
   * @param key The row's Build tree key.
   * @param slot Where among the other rows it was dropped, from the top.
   */
  function moveRowInTree(key:Int, slot:Int):Void
  {
    var data:Null<StageData> = getStageData(getSelectedStage());
    if (data == null) return;
    var entries:Array<BuildTreeEntry> = getBuildTreeOrder(data);
    var moved:Null<BuildTreeEntry> = null;
    for (i => entry in entries)
    {
      if (entry.key != key) continue;
      if (i == slot) return;
      moved = entry;
    }
    if (moved == null) return;
    var others:Array<BuildTreeEntry> = [for (entry in entries) if (entry.key != key) entry];
    if (others.length == 0) return;

    var front:Null<BuildTreeEntry> = slot > 0 ? others[slot - 1] : null;
    var behind:Null<BuildTreeEntry> = slot < others.length ? others[slot] : null;
    var z:Int = behind != null ? behind.z + 1 : (front?.z ?? 0) - 1;
    var shift:Int = front != null ? z + 1 - front.z : 0;

    var movedEntry:BuildTreeEntry = moved;
    editStageData(movedEntry.charIndex != null ? 'Move Character' : 'Move Prop', null, function(edited)
    {
      setEntryZIndex(edited, movedEntry, z);
      if (shift <= 0) return;
      for (entry in others.slice(0, slot)) setEntryZIndex(edited, entry, entry.z + shift);
    });
    refresh();
  }

  static function setEntryZIndex(data:StageData, entry:BuildTreeEntry, z:Int):Void
  {
    var propIndex:Null<Int> = entry.propIndex;
    var charIndex:Null<Int> = entry.charIndex;
    if (propIndex != null) data.props[propIndex].zIndex = z;
    else if (charIndex != null)
    {
      var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, STAGE_CHARACTER_TYPES[charIndex]);
      if (charData != null) charData.zIndex = z;
    }
  }

  /**
   * The index of the prop selected in the Build tab, or `-1` for none.
   */
  public var selectedPropIndex(default, null):Int = -1;

  /**
   * Select a prop in the Build tab.
   * @param index The prop's index in the stage data, or `-1` to select none.
   * @param scrollTo Whether to scroll the tree to it.
   */
  public function selectProp(index:Int, scrollTo:Bool):Void
  {
    if (index >= 0 && isPropLocked(index)) index = -1;
    if (index == selectedPropIndex && selectedBuildCharacter < 0) return;
    selectedPropIndex = index;
    selectedBuildCharacter = -1;
    showBuildSelection(scrollTo);
  }

  /**
   * The index in `STAGE_CHARACTER_TYPES` of the stage character selected in the Build tab, or `-1` for none.
   */
  public var selectedBuildCharacter(default, null):Int = -1;

  /**
   * Select one of the stage's characters in the Build tab.
   * @param index The character's index in `STAGE_CHARACTER_TYPES`, or `-1` to select none.
   */
  public function selectBuildCharacter(index:Int, scrollTo:Bool):Void
  {
    if (index == selectedBuildCharacter && selectedPropIndex < 0) return;
    selectedBuildCharacter = index;
    selectedPropIndex = -1;
    showBuildSelection(scrollTo);
  }

  public function selectBuildCharacterType(type:CharacterType, scrollTo:Bool):Void
  {
    selectBuildCharacter(STAGE_CHARACTER_TYPES.indexOf(type), scrollTo);
  }

  function showBuildSelection(scrollTo:Bool):Void
  {
    var key:Null<Int> = getBuildTreeKey();
    setTreeSelection(propTree, key);
    if (!scrollTo || key == null) return;
    var row:Null<HBox> = propTree.rowsByKey.get(key);
    if (row != null) Toolkit.callLater(() -> stagePropsScroll.ensureVisible(row));
  }

  /**
   * The key of the selected row in the Build tree.
   */
  function getBuildTreeKey():Null<Int>
  {
    if (selectedBuildCharacter >= 0) return getCharacterTreeKey(selectedBuildCharacter);
    return selectedPropIndex >= 0 ? selectedPropIndex : null;
  }

  static function getCharacterTreeKey(index:Int):Int
  {
    return -1 - index;
  }

  /**
   * Whether the Build tab of a stage is showing.
   */
  public function isBuildTabActive():Bool
  {
    return !hidden && getSelectedStage() != null && propertiesStageTabs.pageIndex == BUILD_TAB_INDEX;
  }

  static final BUILD_TAB_INDEX:Int = 1;

  static function hasPropName(prop:StageDataProp):Bool
  {
    return prop.name != null && prop.name.length > 0;
  }

  static function getPropName(prop:StageDataProp):String
  {
    return hasPropName(prop) ? prop.name : '(unnamed)';
  }

  /**
   * What kind of sprite the stage makes for a prop.
   */
  static function getPropKind(prop:StageDataProp):String
  {
    if (prop.assetPath.startsWith('#')) return 'Solid';
    if ((prop.animations ?? []).length > 0) return 'Animated';
    return 'Sprite';
  }

  /**
   * Change the stage data of one of the stage's props.
   * @param property What is changed, for the Edit menu.
   */
  function editStageProp(index:Int, property:String, mergeKey:Null<String>, change:StageDataProp->Void):Void
  {
    if (refreshing || areFieldsSettling()) return;

    var stage:Null<AssetEditorObject> = getSelectedStage();
    var data:Null<StageData> = getStageData(stage);
    var prop:Null<StageDataProp> = data?.props[index];
    if (stage == null || prop == null) return;

    var edited:StageDataProp = EditStagePropCommand.copyProp(prop);
    change(edited);
    if (EditStagePropCommand.describeProp(edited) == EditStagePropCommand.describeProp(prop)) return;
    assetEditorState.performCommand(new EditStagePropCommand(stage, index, EditStagePropCommand.copyProp(prop), edited, 'Change Prop $property',
      mergeKey != null ? 'prop$index:$mergeKey' : null));
  }

  /**
   * The fields of one of the stage's props.
   * @param getRowLabel The label of the prop's row.
   */
  function buildPropPanel(index:Int, prop:StageDataProp, getRowLabel:Void->Null<Label>):VBox
  {
    var panel:VBox = makeTreePanel();
    var isSolidColor:Bool = prop.assetPath.startsWith('#');
    var isAnimated:Bool = (prop.animations ?? []).length > 0;

    var name:TextField = new TextField();
    name.text = prop.name ?? '';
    name.placeholder = 'Unnamed';
    name.onChange = function(_)
    {
      var value:String = name.text ?? '';
      var rowLabel:Null<Label> = getRowLabel();
      if (rowLabel != null)
      {
        rowLabel.text = value.length > 0 ? value : '(unnamed)';
        rowLabel.styleString = value.length > 0 ? '' : TREE_DIM_STYLE;
      }
      editStageProp(index, 'Name', 'name', function(p)
      {
        if (value.length > 0) p.name = value;
        else
          Reflect.deleteField(p, 'name');
      });
    };
    name.tooltip = 'Scripts find the prop by this name.';
    panel.addComponent(makeFieldRow('Name', [name]));

    if (isSolidColor)
    {
      var asset:Label = makeDimLabel(prop.assetPath.toUpperCase());
      var colorButton:Button = makeTextButton('Pick...', "Choose the rectangle's color.");
      colorButton.onClick = _ -> pickColor(asset, hex -> editStageProp(index, 'Color', 'assetPath', p -> p.assetPath = hex));
      panel.addComponent(makeFieldRow('Color', [asset, colorButton]));
    }
    else if (isAnimated)
    {
      var textureLabel:Label = makeDimLabel(describePropAsset(prop.assetPath));
      textureLabel.tooltip = prop.assetPath;
      panel.addComponent(makeFieldRow('Texture', [textureLabel]));

      var browseXml:Button = makeTextButton('Load XML...', 'Choose a Sparrow spritesheet XML, with its PNG beside it.');
      browseXml.onClick = _ -> FileUtil.browseForFile('Choose a Spritesheet XML', [FileUtil.FILE_FILTER_XML],
        file -> loadAnimatedPropTexture(index, file.fullPath ?? '', textureLabel));
      var browseFolder:Button = makeTextButton('Load Folder...', 'Choose a texture atlas folder, with an Animation.json in it.');
      browseFolder.onClick = _ -> FileUtil.browseForDirectory('Choose a Texture Atlas Folder', path -> loadAnimatedPropTexture(index, path, textureLabel));
      browseXml.percentWidth = 50;
      browseFolder.percentWidth = 50;
      panel.addComponent(makeHBox([browseXml, browseFolder]));
    }
    else
    {
      var textureLabel:Label = makeDimLabel(describePropAsset(prop.assetPath));
      textureLabel.tooltip = prop.assetPath;
      panel.addComponent(makeFieldRow('Texture', [textureLabel]));

      var textureButton:Button = makeTextButton('Load PNG...', 'Choose a PNG image.');
      textureButton.onClick = _ -> pickPropTexture(index, textureLabel);
      textureButton.percentWidth = 100;
      panel.addComponent(makeHBox([textureButton]));
    }

    panel.addComponent(trackBuildPosition(makeXYRow('Position', prop.position, 1, -99999, 99999, 0,
      (x, y) -> editStageProp(index, 'Position', 'position', p -> p.position = [x, y]))));

    var zIndex:NumberStepper = makeStepper(prop.zIndex ?? 0, 1, -99999, 99999);
    buildZIndexStepper = zIndex;
    zIndex.onChange = _ -> editStageProp(index, 'Z-Index', 'zIndex', p -> p.zIndex = Std.int(zIndex.pos));
    zIndex.tooltip = 'Higher z-indexes are drawn in front.';
    panel.addComponent(makeFieldRow('Z-Index', [zIndex]));

    var scaleValues:Array<Float> = switch (prop.scale ?? Left(1.0))
    {
      case Left(value): [value, value];
      case Right(values): [values[0], values[1]];
    };
    var scaleName:String = isSolidColor ? 'Size' : 'Scale';
    panel.addComponent(makeXYRow(scaleName, scaleValues, isSolidColor ? 1 : 0.05, isSolidColor ? 1 : 0.01, 99999, isSolidColor ? 0 : 2,
      (x, y) -> editStageProp(index, scaleName, 'scale', p -> p.scale = x == y ? Left(x) : Right([x, y])),
      isSolidColor ? 'The size of the rectangle, in pixels.' : 'How much the texture is scaled.'));

    panel.addComponent(makeXYRow('Scroll', prop.scroll ?? [1, 1], 0.05, -100, 100, 2,
      (x, y) -> editStageProp(index, 'Scroll', 'scroll', p -> p.scroll = [x, y]), 'How much the prop moves with the camera, for parallax.'));

    var alpha:Slider = makeSlider(prop.alpha ?? 1.0, 0.05, 0, 1, 2);
    var alphaLabel:Label = makeSliderLabel(alpha.pos);
    alpha.onChange = function(_)
    {
      alphaLabel.text = formatSliderValue(alpha.pos);
      editStageProp(index, 'Alpha', 'alpha', p -> p.alpha = alpha.pos);
    };
    panel.addComponent(makeFieldRow('Alpha', [alpha, alphaLabel]));

    var angle:NumberStepper = makeStepper(prop.angle ?? 0.0, 1, -360, 360);
    angle.onChange = _ -> editStageProp(index, 'Angle', 'angle', p -> p.angle = angle.pos);
    panel.addComponent(makeFieldRow('Angle', [angle]));

    if (!isSolidColor)
    {
      var tintLabel:Label = makeDimLabel((prop.color ?? '#FFFFFF').toUpperCase());
      var tintButton:Button = makeTextButton('Pick...', 'Choose a color the prop is tinted with. White is no tint.');
      tintButton.onClick = _ -> pickColor(tintLabel, hex -> editStageProp(index, 'Tint', 'color', p -> p.color = hex));
      panel.addComponent(makeFieldRow('Tint', [tintLabel, tintButton]));
    }

    var blend:DropDown = makeTextDropDown([for (mode in PROP_BLEND_MODES) mode.length > 0 ? mode : 'none'],
      Std.int(Math.max(0, PROP_BLEND_MODES.indexOf((prop.blend ?? '').toLowerCase()))));
    blend.onChange = function(_)
    {
      var mode:String = PROP_BLEND_MODES[blend.selectedIndex] ?? '';
      editStageProp(index, 'Blend Mode', 'blend', p -> p.blend = mode);
    };
    panel.addComponent(makeFieldRow('Blend', [blend]));

    panel.addComponent(makeHBox([
      makePropCheckBox('Flip X', prop.flipX ?? false, value -> editStageProp(index, 'Flip X', 'flipX', p -> p.flipX = value)),
      makePropCheckBox('Flip Y', prop.flipY ?? false, value -> editStageProp(index, 'Flip Y', 'flipY', p -> p.flipY = value)),
      makePropCheckBox('Pixel', prop.isPixel ?? false, value -> editStageProp(index, 'Pixel', 'isPixel', p -> p.isPixel = value))
    ]));

    if (isAnimated || (prop.danceEvery ?? 0.0) != 0)
    {
      var danceEvery:NumberStepper = makeStepper(prop.danceEvery ?? 0.0, 0.25, 0, 64, 2);
      danceEvery.onChange = _ -> editStageProp(index, 'Dance Every', 'danceEvery', p -> p.danceEvery = danceEvery.pos);
      danceEvery.tooltip = 'Dances every this many beats. 0 never dances.';
      panel.addComponent(makeFieldRow('Dance every', [danceEvery]));
    }

    if (isAnimated) buildPropAnimationsSection(index, panel);
    if (isAnimated && (prop.animType ?? '').toLowerCase() == 'animateatlas') buildPropAtlasSection(index, prop, panel);

    return panel;
  }

  // ==============================
  // PROP ANIMATIONS
  // ==============================

  /**
   * Whether the Animations section of a prop's panel is open.
   */
  var propAnimationsOpen:Bool = true;

  /**
   * The animation picked in each prop's Animations section, by the prop's index.
   */
  var propAnimationSelection:Map<Int, String> = [];

  /**
   * The Animations section of a prop's panel.
   */
  function buildPropAnimationsSection(index:Int, panel:VBox):Void
  {
    var body:VBox = addSection(panel, 'Animations', propAnimationsOpen, open -> propAnimationsOpen = open);
    propAnimationsBody = body;
    fillPropAnimations(index, body);
  }

  /**
   * The body of the Animations section open in the Build tab.
   */
  var propAnimationsBody:Null<VBox> = null;

  /**
   * Whether the selected prop's animations are being previewed, with its Animations section open.
   */
  function isPropAnimationPreviewActive():Bool
  {
    if (!isBuildTabActive() || selectedPropIndex < 0 || !propAnimationsOpen) return false;
    return (getLiveProp(selectedPropIndex)?.animations ?? []).length > 0;
  }

  /**
   * Handle the Animation tab's keybinds for the previewed prop.
   */
  function handlePropAnimationKeybinds():Void
  {
    var index:Int = selectedPropIndex;
    var keys = FlxG.keys;
    var control:Bool = InputUtil.pressedControlOrCommand();
    var shift:Bool = keys.pressed.SHIFT;

    if (keys.justPressed.G && !control)
    {
      editStageProp(index, 'Flip X', null, p -> p.flipX = !(p.flipX ?? false));
      refresh();
    }

    // Arrow keys move the offset, also while holding Ctrl (Cmd).
    var offsetStep:Float = control ? 1 : (shift ? 10 : 5);
    if (keys.justPressed.RIGHT) nudgePropAnimationOffset(index, -offsetStep, 0);
    else if (keys.justPressed.LEFT) nudgePropAnimationOffset(index, offsetStep, 0);
    else if (keys.justPressed.UP) nudgePropAnimationOffset(index, 0, offsetStep);
    else if (keys.justPressed.DOWN) nudgePropAnimationOffset(index, 0, -offsetStep);

    // Everything else is skipped while holding Ctrl (Cmd).
    if (control) return;

    if (keys.justPressed.E || keys.justPressed.RBRACKET) stepPropAnimation(index, 1);
    else if (keys.justPressed.Q || keys.justPressed.LBRACKET) stepPropAnimation(index, -1);

    if (keys.justPressed.SPACE) playOrSelectPropAnimation(index, getPropAnimation(index, 'danceLeft') != null ? 'danceLeft' : 'idle');

    if (keys.justPressed.ENTER)
    {
      var name:Null<String> = getPreviewedPropAnimation();
      if (name != null) playPropAnimation(index, name);
    }
  }

  function getPropAnimation(index:Int, name:Null<String>):Null<AnimationData>
  {
    for (anim in getLiveProp(index)?.animations ?? [])
    {
      if (anim.name == name) return anim;
    }
    return null;
  }

  /**
   * Switch the prop to its next or previous animation, wrapping around.
   */
  function stepPropAnimation(index:Int, direction:Int):Void
  {
    var animations:Array<AnimationData> = getLiveProp(index)?.animations ?? [];
    if (animations.length == 0) return;
    var current:Null<AnimationData> = getPropAnimation(index, getPreviewedPropAnimation());
    var i:Int = current != null ? animations.indexOf(current) : -1;
    selectPropAnimation(index, animations[(i + direction + animations.length) % animations.length].name);
  }

  /**
   * Replay the prop's animation if it's already picked, otherwise pick it.
   */
  function playOrSelectPropAnimation(index:Int, name:String):Void
  {
    if (getPropAnimation(index, name) == null) return;
    if (name == getPreviewedPropAnimation()) playPropAnimation(index, name);
    else
      selectPropAnimation(index, name);
  }

  function selectPropAnimation(index:Int, name:String):Void
  {
    propAnimationSelection.set(index, name);
    playPropAnimation(index, name);
    refillPreviewedPropAnimations(index);
  }

  /**
   * Move the offset of the prop's picked animation.
   */
  function nudgePropAnimationOffset(index:Int, x:Float, y:Float):Void
  {
    var anim:Null<AnimationData> = getPropAnimation(index, getPreviewedPropAnimation());
    if (anim == null) return;
    var offsets:Array<Float> = anim.offsets ?? [0, 0];
    var newOffsets:Array<Float> = [offsets[0] + x, offsets[1] + y];
    editPropAnimation(index, anim.name, 'Offsets', a -> a.offsets = newOffsets);
    refillPreviewedPropAnimations(index);
  }

  function refillPreviewedPropAnimations(index:Int):Void
  {
    var body:Null<VBox> = propAnimationsBody;
    if (body != null) refillPropAnimations(index, body);
  }

  /**
   * Add a section which opens and closes when its header is clicked.
   * @param onToggle Called with whether it's open, after it's clicked.
   * @return The section's body.
   */
  function addSection(panel:VBox, text:String, open:Bool, onToggle:Bool->Void):VBox
  {
    var header:HBox = new HBox();
    header.percentWidth = 100;
    header.styleString = TREE_ROW_STYLE;
    var icon:Image = new Image();
    icon.resource = open ? TREE_EXPANDED_ICON : TREE_COLLAPSED_ICON;
    icon.verticalAlign = 'center';
    header.addComponent(icon);
    var title:Label = new Label();
    title.text = text;
    title.verticalAlign = 'center';
    header.addComponent(title);
    panel.addComponent(header);

    var body:VBox = new VBox();
    body.percentWidth = 100;
    body.styleString = 'padding-left: 16px; spacing: 6px; background-opacity: 0;';
    body.hidden = !open;
    panel.addComponent(body);

    header.onClick = function(_)
    {
      open = !open;
      body.hidden = !open;
      icon.resource = open ? TREE_EXPANDED_ICON : TREE_COLLAPSED_ICON;
      onToggle(open);
    };
    return body;
  }

  // ==============================
  // TEXTURE ATLAS SETTINGS
  // ==============================

  static final FILTER_QUALITY_NAMES:Array<String> = ['High', 'Medium', 'Low', 'Rudy'];

  /**
   * Whether the Texture Atlas section of a prop's panel is open.
   */
  var propAtlasOpen:Bool = true;

  /**
   * Whether the Texture Atlas section of the Metadata tab is open.
   */
  var characterAtlasOpen:Bool = true;

  /**
   * The Texture Atlas section of a prop's panel.
   */
  function buildPropAtlasSection(index:Int, prop:StageDataProp, panel:VBox):Void
  {
    var body:VBox = addSection(panel, 'Texture Atlas', propAtlasOpen, open -> propAtlasOpen = open);
    var defaults:TextureAtlasData = {
      swfMode: false,
      cacheOnLoad: false,
      filterQuality: 1,
      uniqueInCache: false,
      applyStageMatrix: false,
      postStageMatrixApply: false,
      useRenderTexture: false
    };
    fillAtlasSettings(body, prop.atlasSettings, defaults,
      (field, change) -> editStageProp(index, 'Atlas $field', null, p -> p.atlasSettings = copyAtlasSettings(p.atlasSettings, change)));
  }

  /**
   * Fill a section with the fields of texture atlas settings.
   * @param defaults The values used for settings which aren't set.
   * @param edit Called with the setting's name, and a change to make to a copy of the settings.
   * @param forcedRenderTexture Whether something other than the settings turned on the render texture, which shows it ticked and locked.
   */
  function fillAtlasSettings(body:VBox, settings:Null<TextureAtlasData>, defaults:TextureAtlasData, edit:(String, TextureAtlasData->Void)->Void,
      forcedRenderTexture:Bool = false):Void
  {
    var shown:TextureAtlasData = copyAtlasSettings(settings, _ -> {});
    var onEdit:(String, TextureAtlasData->Void)->Void = edit;
    edit = function(field, apply)
    {
      var edited:TextureAtlasData = copyAtlasSettings(shown, apply);
      if (describeAtlasSettings(edited, defaults) == describeAtlasSettings(shown, defaults)) return;
      shown = edited;
      onEdit(field, apply);
    };
    var swfMode:CheckBox = makePropCheckBox('SWF mode', settings?.swfMode ?? defaults.swfMode ?? false, v -> edit('SWF Mode', a -> a.swfMode = v));
    swfMode.tooltip = 'Act as if it was exported as an SWF, so MovieClip symbols play.';
    var cacheOnLoad:CheckBox = makePropCheckBox('Cache on load', settings?.cacheOnLoad ?? defaults.cacheOnLoad ?? false, v -> edit('Cache On Load', a -> a.cacheOnLoad = v));
    cacheOnLoad.tooltip = 'Cache filters and masks when the atlas is loaded.';
    body.addComponent(makeHBox([swfMode, cacheOnLoad]));

    var uniqueInCache:CheckBox = makePropCheckBox('Unique in cache', settings?.uniqueInCache ?? defaults.uniqueInCache ?? false,
      v -> edit('Unique In Cache', a -> a.uniqueInCache = v));
    uniqueInCache.tooltip = 'Use a new slot in the cache.';
    var useRenderTexture:CheckBox = makePropCheckBox('Render texture', forcedRenderTexture || (settings?.useRenderTexture ?? defaults.useRenderTexture ?? false),
      v -> if (!forcedRenderTexture) edit('Render Texture', a -> a.useRenderTexture = v));
    useRenderTexture.tooltip = 'Render as one texture. Needed for alpha, shaders and blend modes.';
    if (forcedRenderTexture)
    {
      useRenderTexture.disabled = true;
      useRenderTexture.tooltip = 'Turned on by a script or shader on the character, not by its data.';
    }
    body.addComponent(makeHBox([uniqueInCache, useRenderTexture]));

    var stageMatrix:CheckBox = makePropCheckBox('Stage matrix', settings?.applyStageMatrix ?? defaults.applyStageMatrix ?? false,
      v -> edit('Stage Matrix', a -> a.applyStageMatrix = v));
    stageMatrix.tooltip = 'Apply the stage matrix, positioning it as it is in Animate.';
    var postStageMatrix:CheckBox = makePropCheckBox('After sprite', settings?.postStageMatrixApply ?? defaults.postStageMatrixApply ?? false,
      v -> edit('Stage Matrix Order', a -> a.postStageMatrixApply = v));
    postStageMatrix.tooltip = 'Apply the stage matrix after the sprite\'s own position, scale and rotation.';
    body.addComponent(makeHBox([stageMatrix, postStageMatrix]));

    var qualityIndex:Int = Std.int(Math.max(0, Math.min(FILTER_QUALITY_NAMES.length - 1, settings?.filterQuality ?? defaults.filterQuality ?? 1)));
    var quality:DropDown = makeTextDropDown(FILTER_QUALITY_NAMES, qualityIndex);
    quality.tooltip = 'The quality of filters in the atlas.';
    quality.percentWidth = 100;
    quality.onChange = function(_)
    {
      // Skip the first change event, and picking what's already shown.
      if (quality.selectedIndex == qualityIndex || quality.selectedIndex < 0) return;
      qualityIndex = quality.selectedIndex;
      var value:Int = qualityIndex;
      edit('Filter Quality', a -> a.filterQuality = value);
    };
    body.addComponent(makeFieldRow('Filter quality', [quality]));
  }

  /**
   * Texture atlas settings as text, with unset ones filled in from the defaults, to compare two.
   */
  static function describeAtlasSettings(settings:TextureAtlasData, defaults:TextureAtlasData):String
  {
    var values:Array<Dynamic> = [
      settings.swfMode ?? defaults.swfMode ?? false,
      settings.cacheOnLoad ?? defaults.cacheOnLoad ?? false,
      settings.uniqueInCache ?? defaults.uniqueInCache ?? false,
      settings.useRenderTexture ?? defaults.useRenderTexture ?? false,
      settings.applyStageMatrix ?? defaults.applyStageMatrix ?? false,
      settings.postStageMatrixApply ?? defaults.postStageMatrixApply ?? false,
      settings.filterQuality ?? defaults.filterQuality ?? 1
    ];
    return values.join('|');
  }

  /**
   * A copy of texture atlas settings, with a change made to it.
   */
  static function copyAtlasSettings(settings:Null<TextureAtlasData>, change:TextureAtlasData->Void):TextureAtlasData
  {
    var copy:TextureAtlasData = settings != null ? (Reflect.copy(settings) ?? {}) : {};
    change(copy);
    return copy;
  }

  /**
   * The prop's data as it is now.
   */
  function getLiveProp(index:Int):Null<StageDataProp>
  {
    return getStageData(getSelectedStage())?.props[index];
  }

  /**
   * Where the stage puts one of its characters now.
   * @param index The character's index in `STAGE_CHARACTER_TYPES`.
   */
  function getLiveStageCharacter(index:Int):Null<StageDataCharacter>
  {
    return AssetEditorStageHandler.getStageCharacterData(getStageData(getSelectedStage()), STAGE_CHARACTER_TYPES[index]);
  }

  /**
   * Fill the Animations section with the picked animation's fields.
   */
  function fillPropAnimations(index:Int, body:VBox):Void
  {
    markFieldsMade();
    body.removeAllComponents();
    var prop:Null<StageDataProp> = getLiveProp(index);
    if (prop == null) return;
    var animations:Array<AnimationData> = prop.animations ?? [];
    var names:Array<String> = [for (anim in animations) anim.name];

    var selected:Null<String> = propAnimationSelection.get(index);
    if (selected == null || !names.contains(selected)) selected = names[0];
    if (selected != null) propAnimationSelection.set(index, selected);
    var current:Null<AnimationData> = null;
    for (anim in animations)
    {
      if (anim.name == selected) current = anim;
    }

    // Picking, adding and removing animations.
    var picker:DropDown = makeTextDropDown(names, names.indexOf(selected ?? ''));
    picker.onChange = function(_)
    {
      var name:Null<String> = names[picker.selectedIndex];
      if (name == null || name == propAnimationSelection.get(index)) return;
      propAnimationSelection.set(index, name);
      playPropAnimation(index, name);
      refillPropAnimations(index, body);
    };
    var add:Button = makeTextButton('+', 'Add an animation.');
    add.onClick = _ -> addPropAnimation(index, body);
    var remove:Button = makeTextButton('-', 'Remove this animation.');
    remove.disabled = current == null;
    remove.onClick = function(_)
    {
      if (current == null) return;
      var name:String = current.name;
      editStageProp(index, 'Remove Animation', null, p -> p.animations = [for (anim in p.animations ?? []) if (anim.name != name) copyAnimation(anim)]);
      propAnimationSelection.remove(index);
      refillPropAnimations(index, body);
    };
    picker.percentWidth = 100;
    body.addComponent(makeHBox([picker, add, remove]));

    if (current == null) return;
    var animName:String = current.name;

    var name:TextField = new TextField();
    name.text = animName;
    name.onChange = function(_)
    {
      var value:String = (name.text ?? '').trim();
      if (value.length == 0 || value == animName || names.contains(value)) return;
      var oldName:String = animName;
      editPropAnimation(index, oldName, 'Name', anim -> anim.name = value);

      if (getLiveProp(index)?.startingAnimation == oldName) editStageProp(index, 'Starting Animation', null, p -> p.startingAnimation = value);
      names[names.indexOf(oldName)] = value;
      propAnimationSelection.set(index, value);
      animName = value;
    };
    body.addComponent(makeFieldRow('Name', [name]));

    var prefix:TextField = new TextField();
    prefix.text = current.prefix ?? '';
    prefix.tooltip = 'The name of the animation in the spritesheet.';
    prefix.onChange = _ -> editPropAnimation(index, animName, 'Prefix', anim -> anim.prefix = prefix.text ?? '');
    body.addComponent(makeFieldRow('Prefix', [prefix]));

    var indices:TextField = new TextField();
    indices.text = AssetEditorCharacterDataHandler.formatFrameIndices(current.frameIndices);
    indices.placeholder = 'e.g. 0-3, 5, 7';
    indices.tooltip = 'Which frames of the prefix to play, in order. Empty plays all of them.';
    indices.onChange = function(_)
    {
      var parsed:Null<Array<Int>> = AssetEditorCharacterDataHandler.parseFrameIndices(indices.text);
      if (parsed == null) return;
      editPropAnimation(index, animName, 'Frame Indices', function(anim)
      {
        if (parsed.length > 0) anim.frameIndices = parsed;
        else
          Reflect.deleteField(anim, 'frameIndices');
      });
    };
    body.addComponent(makeFieldRow('Frame indices', [indices]));

    var frameRate:NumberStepper = makeStepper(current.frameRate ?? 24, 1, 1, 240);
    frameRate.onChange = _ -> editPropAnimation(index, animName, 'Frame Rate', anim -> anim.frameRate = Std.int(frameRate.pos));
    body.addComponent(makeFieldRow('Frame rate', [frameRate]));

    body.addComponent(makeXYRow('Offsets', current.offsets ?? [0, 0], 1, -9999, 9999, 0,
      (x, y) -> editPropAnimation(index, animName, 'Offsets', anim -> anim.offsets = [x, y])));

    body.addComponent(makeHBox([
      makePropCheckBox('Loop', current.looped ?? false, value -> editPropAnimation(index, animName, 'Looped', anim -> anim.looped = value)),
      makePropCheckBox('Flip X', current.flipX ?? false, value -> editPropAnimation(index, animName, 'Flip X', anim -> anim.flipX = value)),
      makePropCheckBox('Flip Y', current.flipY ?? false, value -> editPropAnimation(index, animName, 'Flip Y', anim -> anim.flipY = value))
    ]));

    // The animation the prop starts on.
    var startingNames:Array<String> = ['(none)'].concat(names);
    var startingIndex:Int = Std.int(Math.max(0, startingNames.indexOf(prop.startingAnimation ?? '(none)')));
    var starting:DropDown = makeTextDropDown(startingNames, startingIndex);
    starting.onChange = function(_)
    {
      // Skip the first change event, and picking what's already shown.
      if (starting.selectedIndex == startingIndex) return;
      startingIndex = starting.selectedIndex;
      var picked:Null<String> = starting.selectedIndex > 0 ? startingNames[starting.selectedIndex] : null;
      if (picked == getLiveProp(index)?.startingAnimation) return;
      editStageProp(index, 'Starting Animation', null, function(p)
      {
        if (picked != null) p.startingAnimation = picked;
        else
          Reflect.deleteField(p, 'startingAnimation');
      });
    };
    body.addComponent(makeFieldRow('Starting anim', [starting]));

    var play:Button = makeTextButton('Play', 'Play this animation on the prop.');
    play.onClick = _ -> playPropAnimation(index, animName);
    play.percentWidth = 100;
    body.addComponent(play);
  }

  /**
   * The animation picked for the prop selected in the Build tab, or its first one.
   */
  public function getPreviewedPropAnimation():Null<String>
  {
    if (selectedPropIndex < 0) return null;
    var prop:Null<StageDataProp> = getLiveProp(selectedPropIndex);
    var animations:Array<AnimationData> = prop?.animations ?? [];
    if (animations.length == 0) return null;
    var picked:Null<String> = propAnimationSelection.get(selectedPropIndex);
    for (anim in animations)
    {
      if (anim.name == picked) return picked;
    }
    return animations[0].name;
  }

  function playPropAnimation(index:Int, name:String):Void
  {
    var stage:Null<AssetEditorObject> = getSelectedStage();
    var sprite:Null<StageProp> = stage != null ? (cast stage.sprite : Stage).dataPropSprites[index] : null;
    var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
    if (bopper != null && bopper.animation.exists(name)) bopper.playAnimation(name, true);
  }

  /**
   * Add an animation to a prop with an unused name, and pick it.
   */
  function addPropAnimation(index:Int, body:VBox):Void
  {
    var prop:Null<StageDataProp> = getLiveProp(index);
    if (prop == null) return;
    var names:Array<String> = [for (anim in prop.animations ?? []) anim.name];
    var name:String = 'anim';
    var n:Int = 1;
    while (names.contains(name)) name = 'anim${++n}';

    var added:AnimationData = {
      name: name,
      prefix: '',
      offsets: [0, 0],
      looped: false,
      frameRate: 24
    };
    editStageProp(index, 'Add Animation', null, p -> p.animations = [for (anim in p.animations ?? []) copyAnimation(anim)].concat([added]));
    propAnimationSelection.set(index, name);
    refillPropAnimations(index, body);
  }

  /**
   * Fill the Animations section again on the next frame.
   */
  function refillPropAnimations(index:Int, body:VBox):Void
  {
    Toolkit.callLater(function()
    {
      if (body.parentComponent != null) fillPropAnimations(index, body);
    });
  }

  /**
   * Change one of a prop's animations.
   */
  function editPropAnimation(index:Int, animName:String, property:String, change:AnimationData->Void):Void
  {
    editStageProp(index, 'Animation $property', 'anim:$animName:$property', function(p)
    {
      var animations:Array<AnimationData> = [for (anim in p.animations ?? []) copyAnimation(anim)];
      for (anim in animations)
      {
        if (anim.name == animName) change(anim);
      }
      p.animations = animations;
    });
  }

  static function copyAnimation(anim:AnimationData):AnimationData
  {
    return Reflect.copy(anim) ?? anim;
  }

  /**
   * A dropdown of text items. Its selection is set before anything listens to it.
   */
  static function makeTextDropDown(items:Array<String>, selectedIndex:Int):DropDown
  {
    var dropDown:DropDown = new DropDown();
    var source:ArrayDataSource<Dynamic> = new ArrayDataSource<Dynamic>();
    for (item in items) source.add({text: item});
    dropDown.dataSource = source;
    dropDown.selectedIndex = selectedIndex;
    return dropDown;
  }

  /**
   * The sprite of the prop or stage character selected in the Build tab.
   */
  public function getSelectedBuildSprite():Null<FlxSprite>
  {
    if (selectedBuildCharacter < 0) return getSelectedPropSprite();
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null || stage.id != treeStageId || !isBuildTabActive()) return null;
    var type:CharacterType = STAGE_CHARACTER_TYPES[selectedBuildCharacter];
    for (object in assetEditorState.placedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character != null && object.parentStage == stage.sprite && character.characterType == type) return character;
    }
    return null;
  }

  /**
   * The sprite of the prop selected in the Build tab.
   */
  public function getSelectedPropSprite():Null<FlxSprite>
  {
    if (selectedPropIndex < 0) return null;
    var stage:Null<AssetEditorObject> = getSelectedStage();
    if (stage == null || stage.id != treeStageId || !isBuildTabActive()) return null;
    return (cast stage.sprite : Stage).dataPropSprites[selectedPropIndex];
  }

  /**
   * A prop's asset as shown: its file name if it's from disk, otherwise its asset path.
   */
  static function describePropAsset(assetPath:String):String
  {
    var name:String = Path.withoutDirectory(assetPath.split(':').pop() ?? assetPath);
    return AssetEditorStageHandler.isExternalPropAsset(assetPath) ? '$name, file' : name;
  }

  /**
   * Open the color wheel from a label's color, and show the picked color on it.
   */
  static function pickColor(label:Label, onPick:String->Void):Void
  {
    var start:Int = (FlxColor.fromString(label.text) ?? FlxColor.WHITE).rgb;
    AssetEditorColorPicker.build(start, function(color)
    {
      var hex:String = color.toHex();
      label.text = hex;
      onPick(hex);
    }, [start, 0xFFFFFF, 0x000000, 0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00, 0xFF00FF]);
  }

  function pickPropTexture(index:Int, label:Label):Void
  {
    FileUtil.browseForFile('Choose a Texture', [FileUtil.FILE_FILTER_PNG], function(file)
    {
      var fullPath:Null<String> = file.fullPath;
      if (fullPath == null) return;
      var base:String = Path.withoutExtension(Path.normalize(fullPath));
      #if sys
      if (!sys.FileSystem.exists('$base.png'))
      {
        AssetEditorSaveHandler.notify(assetEditorState, "Couldn't Load Texture", 'No PNG named "${Path.withoutDirectory(base)}.png" was found beside the XML.',
          NotificationType.Error);
        return;
      }
      #end
      label.text = describePropAsset(base);
      label.tooltip = base;
      editStageProp(index, 'Texture', 'assetPath', p -> p.assetPath = base);
    });
  }

  /**
   * Load a spritesheet or texture atlas for an animated prop.
   * @param path The spritesheet XML or PNG, or the texture atlas folder.
   */
  function loadAnimatedPropTexture(index:Int, path:String, label:Label):Void
  {
    var result = AssetEditorCharacterTexture.load(path);
    var texture:Null<AssetEditorCharacterTexture> = result.texture;
    if (texture == null)
    {
      AssetEditorSaveHandler.notify(assetEditorState, "Couldn't Load Texture", result.error ?? 'Failed to load "$path".', NotificationType.Error);
      return;
    }

    assetEditorState.externalPropTextures.set(texture.path, texture);
    var animType:String = texture.type == AssetEditorTextureType.ANIMATE_ATLAS ? 'animateatlas' : 'sparrow';
    label.text = describePropAsset(texture.path);
    label.tooltip = texture.path;
    editStageProp(index, 'Texture', 'assetPath', function(p)
    {
      p.assetPath = texture.path;
      p.animType = animType;
    });
  }

  /**
   * A checkbox for a prop's panel. It's set before anything listens to it.
   */
  static function makePropCheckBox(text:String, value:Bool, onChange:Bool->Void):CheckBox
  {
    var checkBox:CheckBox = new CheckBox();
    checkBox.text = text;
    checkBox.selected = value;
    checkBox.onChange = _ -> onChange(checkBox.selected);
    return checkBox;
  }

  /**
   * The longest name shown on a character button.
   */
  static final CHARACTER_BUTTON_NAME_LIMIT:Int = 8;

  /**
   * Show a character's icon and name on a button, or None.
   */
  static function showCharacterOnButton(button:Button, charId:String):Void
  {
    var data:Null<CharacterData> = charId.length > 0 ? CharacterRegistry.instance.fetchCharacterData(charId) : null;
    if (data == null)
    {
      button.icon = null;
      button.text = 'None';
      return;
    }

    var icon = CharacterRegistry.getCharPixelIconAsset(charId);
    button.icon = icon != null ? haxe.ui.util.Variant.fromImageData(icon) : null;
    button.text = data.name.length > CHARACTER_BUTTON_NAME_LIMIT ? '${data.name.substr(0, CHARACTER_BUTTON_NAME_LIMIT)}.' : data.name;
  }

  public static function build(assetEditorState:AssetEditorState):AssetEditorPropertiesToolbox
  {
    return new AssetEditorPropertiesToolbox(assetEditorState);
  }
}

/**
 * A list where each row opens to a panel below it.
 */
typedef BuildTreeEntry =
{
  var key:Int;
  var z:Int;

  /**
   * The order it's added to the stage in.
   */
  var order:Int;

  var detail:String;
  var ?charIndex:Int;
  var ?propIndex:Int;
}

class AssetEditorTreeList
{
  public var container:Null<VBox> = null;

  /**
   * The open rows, by key.
   */
  public var expanded:Map<Int, Bool> = [];

  public var rows:Array<HBox> = [];
  public var rowsByKey:Map<Int, HBox> = [];
  public var icons:Map<Int, Image> = [];

  /**
   * The dim text at the end of rows, by key.
   */
  public var details:Map<Int, Label> = [];

  /**
   * The panels showing below rows, by key.
   */
  public var panels:Map<Int, VBox> = [];

  public var panelBuilders:Map<Int, Void->VBox> = [];

  /**
   * What each open panel showed when it was built.
   */
  public var panelSignatures:Map<Int, String> = [];

  /**
   * Describes what a panel shows, to tell when it needs rebuilding.
   */
  public var panelSignature:Null<Int->String> = null;

  /**
   * Describes the rows, to tell when the tree needs rebuilding.
   */
  public var rowsSignature:String = '';
  public var hovered:Null<HBox> = null;

  /**
   * The selected row's key.
   */
  public var selectedKey:Null<Int> = null;

  public var selected:Null<HBox> = null;

  public function new()
  {
  }
}
#end
