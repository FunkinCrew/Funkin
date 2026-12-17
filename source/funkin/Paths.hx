package funkin;

import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinSprite.AtlasSpriteSettings;
import funkin.util.macro.ConsoleMacro;
import haxe.io.Path;
import openfl.display.BitmapData;
import openfl.utils.AssetType;
import polymod.Polymod;

using StringTools;

/**
 * A utility class which handles determining asset paths.
 */
@:nullSafety
@:access(polymod.Polymod)
class Paths implements ConsoleClass
{
  @:deprecated("You don't need to call this function anymore.")
  public static function setCurrentLevel(level:String):Void
  {
    trace('Paths.setCurrentLevel($level) is deprecated, this does nothing!');
  }

  /**
   * Remove a library from an asset path string.
   * @param path The asset path string to remove the library from.
   * @return The asset path string without the library prefix.
   */
  @:allow(funkin.memory.FunkinMemory)
  public static function stripLibrary(key:String):String
  {
    var parts:Array<String> = key.split(':');
    if (parts.length < 2) return key;
    return parts[1];
  }

  /**
   * Fetch a library from an asset path string.
   * @param path The asset path string to get the library from.
   * @return The library name, or 'default' if no library is specified.
   */
  public static function getLibrary(key:String):String
  {
    var parts:Array<String> = key.split(':');
    if (parts.length < 2) return 'default';
    return parts[0];
  }

  static function getPath(key:String, type:AssetType, ?library:String):String
  {
    return funkin.modding.compat.Paths.getPath(key, library);
  }

  public static function getLibraryPath(key:String, library = 'default'):String
  {
    if (library == 'default' || library == 'preload') return 'assets/$key';

    return '$library:assets/$key';
  }

  public static function file(key:String, type:AssetType = TEXT, ?library:String):String
  {
    return getPath(key, type, library);
  }

  public static function animateAtlas(key:String, ?library:String):String
  {
    var animPath:String = Paths.json('$key/Animation', library);
    return haxe.io.Path.directory(animPath);
  }

  public static function txt(key:String, ?library:String):String
  {
    return getPath('$key.txt', TEXT, library);
  }

  public static function frag(key:String, ?library:String):String
  {
    return getPath('$key.frag', TEXT, library);
  }

  public static function vert(key:String, ?library:String):String
  {
    return getPath('$key.vert', TEXT, library);
  }

  public static function xml(key:String, ?library:String):String
  {
    return getPath('$key.xml', TEXT, library);
  }

  public static function json(key:String, ?library:String):String
  {
    return getPath('$key.json', TEXT, library);
  }

  public static function srt(key:String, ?library:String, ?directory:String = ''):String
  {
    return getPath('$directory$key.srt', TEXT, library);
  }

  public static function sound(key:String, ?library:String):String
  {
    return getPath('$key.${Constants.EXT_SOUND}', SOUND, library);
  }

  public static function soundRandom(key:String, min:Int, max:Int, ?library:String):String
  {
    return sound(key + FlxG.random.int(min, max), library);
  }

  public static function music(key:String, ?library:String):String
  {
    return getPath('$key.${Constants.EXT_SOUND}', MUSIC, library);
  }

  public static function videos(key:String, ?library:String):String
  {
    final path:Path = new Path(key);

    if (path.ext != null)
    {
      return getPath(key, BINARY, library);
    }

    return getPath('$key.${Constants.EXT_VIDEO}', BINARY, library);
  }

  public static function voices(song:String, ?variation:String, ?suffix:String = ''):String
  {
    if (suffix == null) suffix = ''; // no suffix, for a sorta backwards compatibility with older-ish voice files

    // Retrieve the voices file relative to the metadata file, else fallback to the normal path (helps with backwards compatibility).
    var metadataPath:String = SongRegistry.instance.getEntryDataPath(song, variation) ?? 'gameplay/songs/${song.toLowerCase()}/';

    return getPath('${metadataPath}Voices$suffix.${Constants.EXT_SOUND}', MUSIC);
  }

  /**
   * Gets the path to an `Inst.ogg` song instrumental from songs:assets/songs/`song`/
   * @param song name of the song to get instrumental for
   * @param suffix any suffix to add to end of song name, used for `-erect` variants usually
   * @param withExtension if it should return with the audio file extension `.ogg`.
   * @return String
   */
  public static function inst(song:String, ?variation:String, suffix:String = '', withExtension:Bool = true):String
  {
    var ext:String = withExtension ? '.${Constants.EXT_SOUND}' : '';

    // Retrieve the voices file relative to the metadata file, else fallback to the normal path (helps with backwards compatibility).
    var metadataPath:String = SongRegistry.instance.getEntryDataPath(song, variation) ?? 'gameplay/songs/${song.toLowerCase()}/';

    return getPath('${metadataPath}Inst$suffix$ext', MUSIC);
  }

  public static function musicMetadata(key:String, suffix:String = '', ?library:String):String
  {
    return getPath('$key-metadata$suffix.json', TEXT, library);
  }

  public static function image(key:String, ?library:String):String
  {
    return getPath('$key.png', IMAGE, library);
  }

  public static function font(key:String, ext:String = 'ttf', validate:Bool = true):String
  {
    return getPath('$key.$ext', FONT);
  }

  public static function ui(key:String, ?library:String):String
  {
    return xml('ui/$key', library);
  }

  /**
   * Loads an image straight out of a specific mod.
   * @param imagePath The asset path of the image, including its extension.
   * @param modId The mod to load the image from.
   * @return The bitmap, or `null` if the mod has neither version (or the device can't use the ASTC one).
   */
  public static function getBitmapDataFromMod(imagePath:String, modId:String):Null<BitmapData>
  {
    var bitmap:Null<BitmapData> = Polymod.assetLibrary.getBitmapDataDirectly(imagePath, modId);
    if (bitmap != null) return bitmap;

    var astcBytes:Null<haxe.io.Bytes> = Polymod.assetLibrary.getBytesDirectly(Path.withExtension(imagePath, 'astc'), modId);
    if (astcBytes == null) return null;

    var context = FlxG.stage.context3D;
    if (context == null || !context.isASTCSupported()) return null;

    return BitmapData.fromTexture(context.createASTCTexture(openfl.utils.ByteArray.fromBytes(astcBytes)), false);
  }

  // deprecated("Use funkin.assets.Assets.getSparrowAtlas() instead")

  public static function getSparrowAtlas(key:String, ?library:String, modId:String = ''):FlxAtlasFrames
  {
    var imagePath:String = image(key, library);
    var xmlPath:String = xml(key, library);

    if (modId != '')
    {
      var bitmap:Null<BitmapData> = getBitmapDataFromMod(imagePath, modId);
      var xml:Null<String> = Polymod.assetLibrary.getTextDirectly(xmlPath, modId);

      if (bitmap == null || xml == null)
      {
        throw 'Could not load FlxAtlasFrames from path "$key" with mod "$modId"';
      }

      return FlxAtlasFrames.fromSparrow(bitmap, xml);
    }
    else
    {
      return FlxAtlasFrames.fromSparrow(imagePath, xmlPath);
    }
  }

  // deprecated("Use funkin.assets.Assets.getAnimateAtlas() instead")

  public static function getAnimateAtlas(key:String, ?library:String, settings:AtlasSpriteSettings):FlxAnimateFrames
  {
    var assetLibrary:String = library ?? '';
    var graphicKey:String = '';

    if (assetLibrary != '')
    {
      graphicKey = animateAtlas(key, assetLibrary);
    }
    else
    {
      graphicKey = animateAtlas(key);
    }

    var validatedSettings:AtlasSpriteSettings = {
      swfMode: settings?.swfMode ?? false,
      cacheOnLoad: settings?.cacheOnLoad ?? false,
      filterQuality: settings?.filterQuality ?? MEDIUM,
      spritemaps: settings?.spritemaps ?? null,
      metadataJson: settings?.metadataJson ?? null,
      cacheKey: settings?.cacheKey ?? null,
      uniqueInCache: settings?.uniqueInCache ?? false,
      onSymbolCreate: settings?.onSymbolCreate ?? null,
      applyStageMatrix: settings?.applyStageMatrix ?? false,
      postStageMatrixApply: settings?.postStageMatrixApply ?? false,
      useRenderTexture: settings?.useRenderTexture ?? false,
    };

    // Validate asset path.
    if (!Assets.exists('${graphicKey}/Animation.json'))
    {
      throw 'No Animation.json file exists at the specified path (${graphicKey})';
    }

    return FlxAnimateFrames.fromAnimate(
      graphicKey,
      validatedSettings.spritemaps,
      validatedSettings.metadataJson,
      validatedSettings.cacheKey,
      validatedSettings.uniqueInCache,
      {
        swfMode: validatedSettings.swfMode,
        cacheOnLoad: validatedSettings.cacheOnLoad,
        filterQuality: validatedSettings.filterQuality,
        onSymbolCreate: validatedSettings.onSymbolCreate
      }
    );
  }

  // deprecated("Use funkin.assets.Assets.getPackerAtlas() instead")

  public static function getPackerAtlas(key:String, ?library:String, modId:String = ''):FlxAtlasFrames
  {
    var imagePath:String = image(key, library);
    var txtPath:String = txt(key, library);

    if (modId != '')
    {
      var bitmap:Null<BitmapData> = getBitmapDataFromMod(imagePath, modId);
      var txt:Null<String> = Polymod.assetLibrary.getTextDirectly(txtPath, modId);

      if (bitmap == null || txt == null)
      {
        throw 'Could not load FlxAtlasFrames from path "$key" with mod "$modId"';
      }

      return FlxAtlasFrames.fromSpriteSheetPacker(bitmap, txt);
    }
    else
    {
      return FlxAtlasFrames.fromSpriteSheetPacker(imagePath, txtPath);
    }
  }
}

enum abstract PathsFunction(String)
{
  public var MUSIC;
  public var INST;
  public var VOICES;
  public var SOUND;
}
