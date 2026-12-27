//+------------------------------------------------------------------+
//|                                                       Button.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include <MQL5_Library\Gui\GuiTextObject.mqh>

#define BTN_STATE_Clicked 1
#define BTN_STATE_NotClicked 0
#define BTN_RetVal_None 0

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Button : public GuiTextObject
  {
public:
   int               returnCode;
                     Button() {}
                     Button(string _name, int _x, int _y, int _width, int _height, string _text, int _returnCode = 1) :
                     GuiTextObject(_name, _x, _y, _width, _height, _text, OBJ_BUTTON)
     {
      returnCode = _returnCode;
     }

   //+------------------------------------------------------------------+
   bool              Create() override
     {
      if(created)
         return true;
      if(!ObjectCreate(0, name, objectType, 0, x, y, x+width, y+height))
        {
         LogObjectFailure("create_button");
         return false;
        }
      if(!ObjectSetString(0, name, OBJPROP_TEXT, text))
        {
         LogObjectFailure("set_text");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x))
        {
         LogObjectFailure("set_position");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y))
        {
         LogObjectFailure("set_position");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_XSIZE, width))
        {
         LogObjectFailure("set_width");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_YSIZE, height))
        {
         LogObjectFailure("set_height");
         return false;
        }
      textStyle.Apply(name);
      objectStyle.Apply(name);
      visible = true;
      created = true;
      LogObjectEvent("object_created");
      return true;
     }

   bool              SetButtonState(bool _clicked)
     {
      bool ok = ObjectSetInteger(0, name, OBJPROP_STATE, _clicked);
      if(!ok)
         LogObjectFailure("set_state");
      return ok;
     }
   bool               IsClicked(bool resetButtonState = true)
     {
      bool clicked = ReadClickState(resetButtonState);
      if(clicked)
        {
         LogEvent ev = Logger.Info("Gui", "button_clicked");
         ev.Str("name", name);
         ev.Int("return_code", returnCode, true);
         ev.Emit();
        }
      return clicked;
     }
   bool               IsClickedQuiet(bool resetButtonState = true)
     {
      return ReadClickState(resetButtonState);
     }
   //+------------------------------------------------------------------+
   int               IsClickedRetVal()
     {
      if(IsClicked())
        {
         return returnCode;
        }
      else
        {
         return BTN_RetVal_None;
        }
     }

private:
   bool              ReadClickState(bool resetButtonState)
     {
      long retVal = ObjectGetInteger(0, name, OBJPROP_STATE);
      if(resetButtonState)
         ObjectSetInteger(0, name, OBJPROP_STATE, BTN_STATE_NotClicked);
      return retVal == 1;
     }
  };
//+------------------------------------------------------------------+
