package funkin.util.plugins;

import flixel.FlxBasic;

/**
 * Handles volume control in a way that is compatible with alternate control schemes.
 */
@:nullSafety
class VolumePlugin extends FlxBasic
{
  public function new()
  {
    super();
  }

  /**
   * Initialize the plugin.
   */
  public static function initialize():Void
  {
    FlxG.plugins.addPlugin(new VolumePlugin());
  }

  /**
   * Whether to ignore volume changes when the Ctrl key is pressed.
   */
  public static var ignoreWithControl:Bool = false;

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (ignoreWithControl && (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)) return;

    var isHaxeUIFocused:Bool = funkin.util.HaxeUIFocusUtil.isFocused();

    if (!isHaxeUIFocused)
    {
      var volumeStep:Float = 0.1 * (elapsed * 60);
      
      // Rebindable volume keys.
      if (PlayerSettings.player1.controls.VOLUME_MUTE) FlxG.sound.toggleMuted();
      else if (PlayerSettings.player1.controls.VOLUME_UP) FlxG.sound.changeVolume(volumeStep);
      else if (PlayerSettings.player1.controls.VOLUME_DOWN) FlxG.sound.changeVolume(-volumeStep);
    }
  }

  override public function destroy():Void
  {
    if (FlxG.plugins.list.contains(this)) FlxG.plugins.remove(this);

    super.destroy();
  }
}
