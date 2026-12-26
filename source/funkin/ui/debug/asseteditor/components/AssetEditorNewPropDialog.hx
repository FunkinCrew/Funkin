package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.util.FlxColor;
import funkin.data.animation.AnimationData;
import funkin.data.stage.StageData;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;
import funkin.util.FileUtil;
import haxe.io.Path;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.dialogs.Dialog;

/**
 * The dialog for adding a prop to the loaded stage.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/asset-editor/dialogs/new-prop.xml'))
class AssetEditorNewPropDialog extends Dialog
{
  static final KIND_IMAGE:Int = 0;
  static final KIND_ANIMATED:Int = 1;
  static final KIND_SOLID:Int = 2;

  var newPropKind:DropDown;
  var newPropTextureRow:HBox;
  var newPropTexture:Label;
  var newPropBrowseRow:HBox;
  var newPropBrowseImage:Button;
  var newPropBrowseXml:Button;
  var newPropBrowseFolder:Button;
  var newPropColorRow:HBox;
  var newPropColor:Label;
  var newPropPickColor:Button;
  var newPropSizeRow:HBox;
  var newPropWidth:NumberStepper;
  var newPropHeight:NumberStepper;
  var newPropName:TextField;
  var newPropZIndex:NumberStepper;
  var newPropError:Label;
  var newPropCancel:Button;
  var newPropCreate:Button;

  var assetEditorState:AssetEditorState;

  /**
   * The picked image's path without its extension, for an Image prop.
   */
  var imagePath:Null<String> = null;

  /**
   * The picked spritesheet or texture atlas, for an Animated prop.
   */
  var texture:Null<AssetEditorCharacterTexture> = null;

  var solidColor:String = '#FFFFFF';

  public function new(assetEditorState:AssetEditorState)
  {
    super();
    this.assetEditorState = assetEditorState;
    this.closable = true;

    newPropKind.selectedIndex = KIND_IMAGE;
    newPropKind.onChange = _ -> showKind();

    newPropBrowseImage.onClick = _ -> FileUtil.browseForFile('Choose an Image', [FileUtil.FILE_FILTER_PNG], function(file)
    {
      var fullPath:Null<String> = file.fullPath;
      if (fullPath == null) return;
      imagePath = Path.withoutExtension(Path.normalize(fullPath));
      showTexture(fullPath);
    });
    newPropBrowseXml.onClick = _ -> FileUtil.browseForFile('Choose a Spritesheet XML', [FileUtil.FILE_FILTER_XML], file -> loadTexture(file.fullPath ?? ''));
    newPropBrowseFolder.onClick = _ -> FileUtil.browseForDirectory('Choose a Texture Atlas Folder', loadTexture);

    newPropPickColor.onClick = _ -> AssetEditorColorPicker.build(((FlxColor.fromString(solidColor) ?? FlxColor.WHITE).rgb : Int), function(picked)
    {
      solidColor = picked.toHex();
      newPropColor.text = solidColor;
    }, [0xFFFFFF, 0x000000, 0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00, 0xFF00FF, 0x00FFFF]);

    newPropCancel.onClick = _ -> hideDialog(DialogButton.CANCEL);
    newPropCreate.onClick = _ -> createProp();

    showKind();
  }

  function getKind():Int
  {
    return newPropKind.selectedIndex < 0 ? KIND_IMAGE : newPropKind.selectedIndex;
  }

  /**
   * Show only the fields the picked kind of prop uses.
   */
  function showKind():Void
  {
    var kind:Int = getKind();
    newPropTextureRow.hidden = kind == KIND_SOLID;
    newPropBrowseRow.hidden = kind == KIND_SOLID;
    newPropBrowseImage.hidden = kind != KIND_IMAGE;
    newPropBrowseXml.hidden = kind != KIND_ANIMATED;
    newPropBrowseFolder.hidden = kind != KIND_ANIMATED;
    newPropColorRow.hidden = kind != KIND_SOLID;
    newPropSizeRow.hidden = kind != KIND_SOLID;

    showTexture(kind == KIND_IMAGE ? imagePath : texture?.path);
    newPropError.text = '';
  }

  /**
   * Show the file name of the picked texture.
   */
  function showTexture(path:Null<String>):Void
  {
    newPropTexture.text = path != null ? AssetEditorCharacterDataHandler.textureName(path) : 'None';
  }

  /**
   * Read a spritesheet or texture atlas for an Animated prop.
   */
  function loadTexture(path:String):Void
  {
    var result = AssetEditorCharacterTexture.load(path);
    texture = result.texture;
    newPropError.text = texture == null ? (result.error ?? 'Couldn\'t load the texture.') : '';
    showTexture(texture?.path);
  }

  /**
   * Make the prop's data from the fields, and add it to the stage.
   */
  function createProp():Void
  {
    var assetPath:String;
    var animType:String = 'sparrow';
    var animations:Array<AnimationData> = [];
    var scale:haxe.ds.Either<Float, Array<Float>> = Left(1.0);

    switch (getKind())
    {
      case 0: // Image
        var path:Null<String> = imagePath;
        if (path == null)
        {
          newPropError.text = 'Choose an image first.';
          return;
        }
        assetPath = path;

      case 1: // Animated
        var picked:Null<AssetEditorCharacterTexture> = texture;
        if (picked == null)
        {
          newPropError.text = 'Choose a spritesheet or texture atlas first.';
          return;
        }
        assetEditorState.externalPropTextures.set(picked.path, picked);
        assetPath = picked.path;
        animType = picked.type == ANIMATE_ATLAS ? 'animateatlas' : 'sparrow';

        var prefixes = picked.listPrefixes();
        var idle:AnimationData = {
          name: 'idle',
          prefix: prefixes.length > 0 ? prefixes[0].name : '',
          offsets: [0, 0],
          looped: true,
          frameRate: 24
        };
        if (prefixes.length > 0 && animType == 'animateatlas') idle.animType = prefixes[0].animType;
        animations.push(idle);

      default: // Solid color
        assetPath = solidColor;
        scale = Right([newPropWidth.pos, newPropHeight.pos]);
    }

    var name:String = (newPropName.text ?? '').trim();
    var prop:StageDataProp = {
      assetPath: assetPath,
      position: [0, 0],
      zIndex: Std.int(newPropZIndex.pos),
      isPixel: false,
      flipX: false,
      flipY: false,
      scale: scale,
      alpha: 1.0,
      danceEvery: 0.0,
      scroll: [1, 1],
      animations: animations,
      startingAnimation: animations.length > 0 ? animations[0].name : null,
      animType: animType,
      angle: 0.0,
      blend: '',
      color: '#FFFFFF'
    };
    if (name.length > 0) prop.name = name;

    if (!AssetEditorStageHandler.requestAddProp(assetEditorState, prop))
    {
      newPropError.text = 'Couldn\'t make the prop. Check its texture.';
      return;
    }
    hideDialog(DialogButton.APPLY);
  }
}
#end
