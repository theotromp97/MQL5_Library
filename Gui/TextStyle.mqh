//+------------------------------------------------------------------+
//|                                                StyleTemplate.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include <MQL5_Library\Logging\Logger.mqh>
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class TextStyle
  {
public:
   int               size;
   color             textColor;
   string            font;
                     TextStyle()
     {
      size = 10;
      textColor = clrBlack;
      font = "Tahoma";
     }
                     TextStyle(int _size, color _textColor, string _font)
     {
      size = _size;
      textColor = _textColor;
      font = _font;
     }
     
     void              LogFailure(string op, string objectName, int error)
       {
        LogEvent ev = Logger.Error("Gui", "text_style_failed");
        ev.Str("name", objectName);
        ev.Str("op", op);
        ev.Int("error", error);
        ev.Emit();
       }

     bool              Apply(string objectName)
     {
      if(!ObjectSetString(0, objectName, OBJPROP_FONT, font))
        {
         LogFailure("apply", objectName, GetLastError());
         return false;
        }
      if(!ObjectSetInteger(0, objectName, OBJPROP_FONTSIZE, size))
        {
         LogFailure("apply", objectName, GetLastError());
         return false;
        }
      if(!ObjectSetInteger(0, objectName, OBJPROP_COLOR, textColor))
        {
         LogFailure("apply", objectName, GetLastError());
         return false;
        }
      return true;
     }
  };
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
TextStyle textDefaultBlack(10, clrBlack,"Tahoma");
TextStyle textDefaultWhite(10, clrWhite,"Tahoma");
//+------------------------------------------------------------------+
