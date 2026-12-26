package funkin.ui.debug.asseteditor;

#if FEATURE_ASSET_EDITOR
import animate.FlxAnimateFrames;
import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.util.FileUtil;
import haxe.io.Path;
import openfl.display.BitmapData;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

enum AssetEditorTextureType
{
  SPARROW;
  ANIMATE_ATLAS;
}

typedef AssetEditorTextureLoadResult =
{
  var ?texture:AssetEditorCharacterTexture;
  var ?error:String;
}

/**
 * A character's texture: a Sparrow spritesheet or an Animate texture atlas.
 */
class AssetEditorCharacterTexture
{
  public final type:AssetEditorTextureType;

  /**
   * The texture atlas folder, or the spritesheet path without its extension.
   */
  public final path:String;

  /**
   * A short description of what was found.
   */
  public final description:String;

  // Sparrow
  var bitmap:Null<BitmapData> = null;
  var xml:Null<String> = null;
  var sparrowFrames:Null<FlxAtlasFrames> = null;
  var prefixes:Null<Array<AssetEditorFramePrefix>> = null;
  // Texture atlas
  var animationJson:Null<String> = null;
  var spritemaps:Array<{graphic:FlxGraphic, json:String}> = [];

  function new(type:AssetEditorTextureType, path:String, description:String)
  {
    this.type = type;
    this.path = path;
    this.description = description;
  }

  /**
   * Load a character texture from a folder or file path.
   * @return The texture, or an error message.
   */
  public static function load(path:String):AssetEditorTextureLoadResult
  {
    #if sys
    path = Path.normalize(path.trim());
    if (path.length == 0) return {error: 'Choose a texture atlas folder or a spritesheet XML.'};
    if (!FileSystem.exists(path)) return {error: 'Couldn\'t find "$path".'};

    try
    {
      if (FileSystem.isDirectory(path))
      {
        if (hasAnimationJson(path)) return {texture: loadAnimateAtlas(path)};

        // Look for a spritesheet in the folder.
        for (file in FileSystem.readDirectory(path))
        {
          if (Path.extension(file).toLowerCase() != 'xml') continue;
          var sheetPath:String = Path.join([path, Path.withoutExtension(file)]);
          if (FileSystem.exists('$sheetPath.png')) return {texture: loadSparrow(sheetPath)};
        }
        return {error: 'The folder has no Animation.json, or spritesheet XML with a matching PNG.'};
      }

      var directory:String = Path.directory(path);
      switch (Path.extension(path).toLowerCase())
      {
        case 'xml' | 'png':
          var sheetPath:String = Path.withoutExtension(path);
          if (FileSystem.exists('$sheetPath.png') && FileSystem.exists('$sheetPath.xml')) return {texture: loadSparrow(sheetPath)};
          // A spritemap PNG inside a texture atlas folder.
          if (hasAnimationJson(directory)) return {texture: loadAnimateAtlas(directory)};
          return {error: 'A spritesheet needs a PNG and an XML with the same name.'};
        case 'json':
          if (hasAnimationJson(directory)) return {texture: loadAnimateAtlas(directory)};
          return {error: 'A texture atlas needs an Animation.json in its folder.'};
        default:
          return {error: 'Choose a texture atlas folder, or a spritesheet XML or PNG.'};
      }
    }
    catch (e:Dynamic)
    {
      return {error: 'Couldn\'t load the texture: $e'};
    }
    #else
    return {error: 'Loading textures from files isn\'t supported on this platform.'};
    #end
  }

  #if sys
  static function hasAnimationJson(folder:String):Bool
  {
    return FileSystem.exists(Path.join([folder, 'Animation.json']));
  }

  static function readBitmap(path:String):BitmapData
  {
    var bitmap:Null<BitmapData> = BitmapData.fromFile(path);
    if (bitmap == null) throw 'Couldn\'t read $path';
    return bitmap;
  }

  static function loadSparrow(sheetPath:String):AssetEditorCharacterTexture
  {
    var name:String = Path.withoutDirectory(sheetPath);
    var texture:AssetEditorCharacterTexture = new AssetEditorCharacterTexture(SPARROW, sheetPath, 'Sparrow spritesheet ($name.png + $name.xml)');
    texture.xml = stripBOM(FileUtil.readStringFromPath('$sheetPath.xml'));
    texture.bitmap = readBitmap('$sheetPath.png');
    return texture;
  }

  static function loadAnimateAtlas(folder:String):AssetEditorCharacterTexture
  {
    var animationJson:String = stripBOM(FileUtil.readStringFromPath(Path.join([folder, 'Animation.json'])));

    var spritemaps:Array<{graphic:FlxGraphic, json:String}> = [];
    var index:Int = 1;
    while (true)
    {
      var spritemapPath:String = Path.join([folder, 'spritemap$index']);
      if (!FileSystem.exists('$spritemapPath.json') || !FileSystem.exists('$spritemapPath.png')) break;

      spritemaps.push({
        graphic: buildGraphic(readBitmap('$spritemapPath.png'), spritemapPath),
        json: stripBOM(FileUtil.readStringFromPath('$spritemapPath.json'))
      });
      index++;
    }
    if (spritemaps.length == 0) throw 'The texture atlas has no spritemap1.json and spritemap1.png.';

    var description:String = 'Texture atlas (${spritemaps.length} spritemap${spritemaps.length == 1 ? '' : 's'})';
    var texture:AssetEditorCharacterTexture = new AssetEditorCharacterTexture(ANIMATE_ATLAS, folder, description);
    texture.animationJson = animationJson;
    texture.spritemaps = spritemaps;
    return texture;
  }
  #end

  /**
   * Copy the texture to a folder.
   * @param folder The folder the character's JSON is saved in.
   * @return The texture's path relative to the folder.
   */
  public function copyTo(folder:String):String
  {
    #if sys
    var source:String = Path.removeTrailingSlashes(path);
    var name:String = Path.withoutDirectory(source);
    if (Path.normalize(Path.directory(source)) == Path.normalize(folder)) return name;

    switch (type)
    {
      case SPARROW:
        for (extension in ['png', 'xml']) File.copy('$path.$extension', Path.join([folder, '$name.$extension']));

      case ANIMATE_ATLAS:
        // Copy every file in the atlas folder.
        var targetFolder:String = Path.join([folder, name]);
        if (!FileSystem.exists(targetFolder)) FileSystem.createDirectory(targetFolder);
        for (file in FileSystem.readDirectory(path))
        {
          var filePath:String = Path.join([path, file]);
          if (!FileSystem.isDirectory(filePath)) File.copy(filePath, Path.join([targetFolder, file]));
        }
    }
    return name;
    #else
    throw 'Copying textures isn\'t supported on this platform.';
    #end
  }

  /**
   * Build the texture's frames.
   */
  public function buildFrames(?settings:animate.FlxAnimateFrames.FlxAnimateSettings):FlxAtlasFrames
  {
    switch (type)
    {
      case SPARROW:
        if (sparrowFrames == null)
        {
          var bitmap:Null<BitmapData> = this.bitmap;
          var xml:Null<String> = this.xml;
          if (bitmap == null || xml == null) throw 'Sparrow texture is missing its data: $path';
          sparrowFrames = FlxAtlasFrames.fromSparrow(buildGraphic(bitmap, path), xml);
        }
        return sparrowFrames;

      case ANIMATE_ATLAS:
        var animationJson:Null<String> = this.animationJson;
        if (animationJson == null) throw 'Texture atlas is missing its data: $path';
        var frames:FlxAnimateFrames = FlxAnimateFrames.fromAnimate(animationJson, [for (spritemap in spritemaps) {
          source: spritemap.graphic,
          json: spritemap.json
        }], null, 'asset-editor:$path', true, settings);
        var collection:Null<FlxGraphic> = frames?.parent;
        if (collection != null) collection.destroyOnNoUse = false;
        return frames;
    }
  }

  /**
   * The frame prefixes in the texture. For texture atlases, the frame labels and symbols.
   */
  public function listPrefixes():Array<AssetEditorFramePrefix>
  {
    if (prefixes == null) prefixes = AssetEditorCharacterDataHandler.listFramePrefixes(buildFrames());
    return prefixes;
  }

  /**
   * Dispose of the texture and its frames.
   */
  public function dispose():Void
  {
    @:privateAccess
    FlxAnimateFrames._cachedAtlases.remove('asset-editor:$path');

    var sparrowGraphic:Null<FlxGraphic> = sparrowFrames?.parent;
    if (sparrowGraphic != null) FlxG.bitmap.remove(sparrowGraphic);
    else
      bitmap?.dispose();
    for (spritemap in spritemaps) FlxG.bitmap.remove(spritemap.graphic);

    sparrowFrames = null;
    bitmap = null;
    xml = null;
    prefixes = null;
    animationJson = null;
    spritemaps = [];
  }

  /**
   * Make a graphic which stays in memory.
   */
  static function buildGraphic(bitmap:BitmapData, key:String):FlxGraphic
  {
    var graphic:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, 'asset-editor:$key');
    graphic.persist = true;
    graphic.destroyOnNoUse = false;
    return graphic;
  }

  static function stripBOM(text:String):String
  {
    return text.replace(String.fromCharCode(0xFEFF), '');
  }
}
#end
