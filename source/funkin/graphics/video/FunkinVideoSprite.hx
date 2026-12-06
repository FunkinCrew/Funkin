package funkin.graphics.video;

#if hxvlc
import funkin.assets.FunkinAssetCache;
import funkin.play.PlayState;
import hxvlc.flixel.FlxVideoSprite;

using StringTools;

/**
 * Not to be confused with FlxVideo, this is a hxvlc based video class.
 */
@:nullSafety
class FunkinVideoSprite extends FlxVideoSprite
{
  public function new(x:Float = 0, y:Float = 0)
  {
    super(x, y);

    if (bitmap != null)
    {
      bitmap.onOpening.add(function():Void
      {
        if (bitmap != null)
        {
          if (PlayState.instance != null)
          {
            bitmap.rate = PlayState.instance.playbackRate;
          }
        }
      });
    }
  }

  /**
   * Whether a load request could make VLC reach the network.
   */
  static function isRemote(location:hxvlc.openfl.Location, ?options:Array<String>):Bool
  {
    if (location != null && (location is String) && cast(location, String).contains('://')) return true;

    if (options != null)
    {
      for (option in options)
      {
        var lower:String = (option ?? '').toLowerCase();
        if (lower.contains('://') || lower.contains('sout') || lower.contains('slave')) return true;
      }
    }

    return false;
  }

  public override function load(location:hxvlc.openfl.Location,
    ?options:Array<String>):Bool
  {
    if (isRemote(location, options))
    {
      trace('Refusing to load a remote video location.');
      return false;
    }

    if (location != null && !(location is haxe.io.Bytes) && (location is String))
    {
      final location:String = cast(location, String);

      if (FunkinAssetCache.instance.hasBytes(location))
      {
        @:nullSafety(Off)
        return super.load(FunkinAssetCache.instance.getBytes(location), options);
      }
    }

    return super.load(location, options);
  }

  public override function precache(location:hxvlc.openfl.Location,
    ?options:Array<String>):Bool
  {
    if (isRemote(location, options))
    {
      trace('Refusing to precache a remote video location.');
      return false;
    }

    if (location != null && !(location is haxe.io.Bytes) && (location is String))
    {
      final location:String = cast(location, String);

      if (FunkinAssetCache.instance.hasBytes(location))
      {
        @:nullSafety(Off)
        return super.precache(FunkinAssetCache.instance.getBytes(location), options);
      }
    }

    return super.precache(location, options);
  }
}
#end
