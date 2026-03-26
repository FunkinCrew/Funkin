package funkin.gamepad;

import flixel.util.FlxColor;
import flixel.input.gamepad.FlxGamepad;

class GamepadLEDHandler
{
  /**
   * A singleton instance of `GamepadLEDHandler`
   */
  public static var instance(get, never):GamepadLEDHandler;

  static var _instance:GamepadLEDHandler = null;

  public static function get_instance():GamepadLEDHandler
  {
    if (GamepadLEDHandler._instance == null) _instance = new GamepadLEDHandler();
    if (GamepadLEDHandler._instance == null) throw "Could not initialize singleton GamepadLEDHandler!";
    return GamepadLEDHandler._instance;
  }

  /**
   * Target gamepad that is used for LED changes.
   */
  public var primaryGamepad(get, never):FlxGamepad;

  public function get_primaryGamepad():FlxGamepad
  {
    return FlxG.gamepads.lastActive;
  }

  /**
   * Current color thats set for the gamepad's LED.
   */
  public var currentLEDColor(get, set):FlxColor;

  var _currentLEDColor:FlxColor;

  public function get_currentLEDColor():FlxColor
  {
    return _currentLEDColor;
  }

  public function set_currentLEDColor(color:FlxColor):FlxColor
  {
    primaryGamepad?.setLED(color);

    return _currentLEDColor = color;
  }

  /**
   * Target color thats should be set for the gamepad's LED.
   */
  public var targetLEDColor:FlxColor;

  public function new()
  {
    setLEDColor(FlxColor.WHITE);

    FlxG.signals.postUpdate.add(updateLED);
  }

  public function setLEDColor(targetColor:FlxColor, instant:Bool = false)
  {
    targetLEDColor = targetColor;

    if (instant)
    {
      currentLEDColor = targetColor;
    }
  }

  public function updateLED():Void
  {
    if (primaryGamepad == null || currentLEDColor == targetLEDColor) return;

    currentLEDColor = FlxColor.interpolate(currentLEDColor, targetLEDColor, FlxG.elapsed * 12);
  }
}
