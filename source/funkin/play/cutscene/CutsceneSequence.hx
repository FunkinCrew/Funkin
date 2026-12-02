package funkin.play.cutscene;

import flixel.util.FlxSort;
import flixel.util.FlxSignal;
import funkin.util.TimerUtil;

@:nullSafety
class CutsceneSequence
{
  /**
   * Events of the sequence.
   */
  public var events:Array<SequenceEvent> = [];

  /**
   * The last played event.
   */
  public var lastEventPlayed:Int = -1;

  /**
   * Index of the final index.
   */
  public var finalEventIndex(get, never):Int;

  public function get_finalEventIndex():Int
  {
    return events.length - 1;
  }

  /**
   * A signal which gets dispatched when the sequence ends.
   */
  public var onComplete:FlxSignal = new FlxSignal();

  /**
   * Current time of the event.
   */
  private var currentTime:Float = 0;

  /**
   * Length of the sequence.
   */
  public var sequenceLength(get, never):Float;

  public function get_sequenceLength():Float
  {
    return events[finalEventIndex].time;
  }

  /**
   * Whether the sequence is playing.
   */
  public var playing:Bool = false;

  /**
   * Whether the sequence is complete.
   */
  public var complete(get, never):Bool;

  public function get_complete():Bool
  {
    return currentTime >= sequenceLength;
  }

  public function new(?events:Array<SequenceEvent>):Void
  {
    if (events != null)
    {
      addEvents(events);
    }
  }

  /**
   * Starts the sequence.
   */
  public function start():Void
  {
    lastEventPlayed = -1;
    currentTime = 0;
    playing = true;
  }

  /**
   * Pause the sequence.
   */
  public function pause():Void
  {
    playing = false;
  }

  /**
   * Resume the sequence.
   */
  public function resume():Void
  {
    playing = true;
  }

  /**
   * Update the sequence.
   * @param elapsed Time elapsed since last frame.
   */
  public function update(elapsed:Float):Void
  {
    if (!playing) return;

    if (complete)
    {
      playing = false;

      return;
    }

    currentTime += elapsed;

    for (i => event in events)
    {
      if (i <= lastEventPlayed) continue;
      trace(event.time);

      if (currentTime >= event.time)
      {
        lastEventPlayed = i;

        event.callback();

        if (i == finalEventIndex)
        {
          onComplete.dispatch();
        }
      }
    }
  }

  /**
   * Add an event to the list.
   * @param time Timestamp to play the event at.
   * @param callback A callback of the event.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function addEvent(time:Float, callback:Void->Void, force:Bool = false):Void
  {
    if (callback == null)
    {
      trace(' WARNING '.bg_yellow().bold() + ' Could not create a sequence event because the callback is null');

      return;
    }

    for (event in events)
    {
      if (event.time == time)
      {
        if (!force)
        {
          trace(' WARNING '.bg_yellow().bold() + ' Could not create a sequence event because it conflicted with an existing event.');

          return;
        }

        events.remove(event);

        break;
      }
    }

    var event:SequenceEvent = {
      time: time,
      callback: callback
    };
    events.push(event);
    refresh();
  }

  /**
   * Adds a list of events into the list.
   * @param events The events to add.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function addEvents(events:Array<SequenceEvent>, force:Bool = false):Void
  {
    if (events == null) return;

    for (event in events)
    {
      addEvent(event.time, event.callback, force);
    }
  }

  /**
   * Removes an event by its time.
   * @param time Time of the event.
   */
  public function removeEvent(time:Float):Void
  {
    for (event in events)
    {
      if (event.time == time)
      {
        events.remove(event);

        return;
      }
    }
  }

  /**
   * Gets an event by its time, removes it and readds with a new timestamp.
   * @param time Current time of the event.
   * @param newTime New time of the event.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function moveEventTimestamp(time:Float, newTime:Float, force:Bool = false)
  {
    var targetEvent:Null<SequenceEvent> = null;
    for (event in events)
    {
      if (event.time == time)
      {
        targetEvent = event;

        events.remove(event);

        break;
      }
    }

    if (targetEvent == null)
    {
      return;
    }

    addEvent(newTime, targetEvent.callback, force);
  }

  /**
   * Sorts the sequence events by time.
   */
  public function refresh():Void
  {
    this.events.sort((a:SequenceEvent, b:SequenceEvent) ->
    {
      return FlxSort.byValues(FlxSort.ASCENDING, a.time, b.time);
    });
  }
}
