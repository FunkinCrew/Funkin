package funkin.util;

import flixel.FlxG;

class MainThreadQueue
{
  static var callbacks:Array<Void->Void> = [];
  static var listening:Bool = false;

  public static function defer(callback:Void->Void):Void
  {
    if (callback == null) return;

    callbacks.push(callback);

    if (!listening)
    {
      listening = true;
      FlxG.signals.preUpdate.add(processCallbacks);
    }
  }

  static function processCallbacks():Void
  {
    if (callbacks.length == 0) return;

    var pending:Array<Void->Void> = callbacks;
    callbacks = [];

    for (callback in pending)
    {
      callback();
    }
  }
}
