package funkin.ui.debug.charting.commands.selection;

import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongDataUtils;
import funkin.ui.debug.charting.commands.ChartEditorCommand;

/**
 * Represents a reversible action to select all notes and events between a given time
 * and the start (or end) of the chart.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class SelectAllItemsBetweenTimeCommand implements ChartEditorCommand
{
  var time:Float;
  var above:Bool;
  var notes:Array<SongNoteData>;
  var events:Array<SongEventData>;
  var shouldSelectNotes:Bool;
  var shouldSelectEvents:Bool;

  public function new(time:Float, above:Bool, shouldSelectNotes:Bool, shouldSelectEvents:Bool)
  {
    this.time = time;
    this.above = above;

    this.notes = [];
    this.events = [];

    this.shouldSelectNotes = shouldSelectNotes;
    this.shouldSelectEvents = shouldSelectEvents;
  }

  /**
   * Perform the action, selecting the relevant notes and events.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    if (above)
    {
      if (shouldSelectNotes)
      {
        for (i in 0...state.currentSongChartNoteData.length)
        {
          if (state.currentSongChartNoteData[i].time < time)
          {
            notes.pushUnique(state.currentSongChartNoteData[i]);
          }
          else
          {
            // We've reached the end of the notes above this time,
            // there's no reason to waste our time running this loop to completion
            break;
          }
        }
      }
      if (shouldSelectEvents)
      {
        for (i in 0...state.currentSongChartEventData.length)
        {
          if (state.currentSongChartEventData[i].time < time)
          {
            events.pushUnique(state.currentSongChartEventData[i]);
          }
          else
          {
            break;
          }
        }
      }
    }
    else // Selecting below the time given
    {
      if (shouldSelectNotes)
      {
        for (i in 0...state.currentSongChartNoteData.length)
        {
          // Backwards for loop (kinda). Neat!
          if (state.currentSongChartNoteData[state.currentSongChartNoteData.length - i - 1].time > time)
          {
            notes.pushUnique(state.currentSongChartNoteData[state.currentSongChartNoteData.length - i - 1]);
          }
          else
          {
            // We've reached the end of the notes below this time,
            // there's no reason to waste our time running this loop to completion
            break;
          }
        }
      }
      if (shouldSelectEvents)
      {
        for (i in 0...state.currentSongChartEventData.length)
        {
          if (state.currentSongChartEventData[state.currentSongChartEventData.length - i - 1].time > time)
          {
            events.pushUnique(state.currentSongChartEventData[state.currentSongChartEventData.length - i - 1]);
          }
          else
          {
            break;
          }
        }
      }
    }

    // Add the notes and events to the selection
    for (note in this.notes)
    {
      state.currentNoteSelection.pushUnique(note);
    }

    for (event in this.events)
    {
      state.currentEventSelection.pushUnique(event);
    }

    // I don't think it's necessary to copy this code in, but someone will make an issue out of this if I don't, I'm sure.
    // If we just selected one or more events (and no notes), then we should make the event data toolbox display the event data for the selected event.
    if (this.notes.length == 0 && this.events.length == 1)
    {
      var eventSelected = this.events[0];

      state.eventKindToPlace = eventSelected.eventKind;

      var eventData = eventSelected.valueAsStruct();

      state.eventDataToPlace = eventData;

      state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT);
    }

    // If we just selected one or more notes (and no events), then we should make the note data toolbox display the note data for the selected note.
    if (this.events.length == 0 && this.notes.length == 1)
    {
      var noteSelected = this.notes[0];

      state.noteKindToPlace = noteSelected.kind;

      // This code is here to parse note data that's not built as a struct for some reason.
      state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_NOTE_DATA_LAYOUT);
    }

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
  }

  /**
   * Reverse the action, deselecting the notes and events that were selected.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    state.currentNoteSelection = SongDataUtils.subtractNotes(state.currentNoteSelection, this.notes);
    state.currentEventSelection = SongDataUtils.subtractEvents(state.currentEventSelection, this.events);

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
  }

  /**
   * Whether the command should display in the undo/redo menu.
   * This should be `false` if no real actions were actually performed.
   *
   * @param state The ChartEditorState to perform the command on.
   * @return Whether the command should be added to the history.
   */
  public function shouldAddToHistory(state:ChartEditorState):Bool
  {
    // This command is undoable. Add to the history if we actually performed an action.
    return (notes.length > 0 || events.length > 0);
  }

  /**
   * Determines if this command changes the data of the chart.
   * @return Whether the save data of the chart changes from this command and should be accounted for.
   */
  public function markSaveDirty():Bool
  {
    return false;
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    var len:Int = notes.length + events.length;

    if (notes.length == 0)
    {
      if (events.length == 1)
      {
        return 'Select Event';
      }
      else
      {
        return 'Select ${events.length} Events';
      }
    }
    else if (events.length == 0)
    {
      if (notes.length == 1)
      {
        return 'Select Note';
      }
      else
      {
        return 'Select ${notes.length} Notes';
      }
    }

    return 'Select ${len} Items';
  }
}
