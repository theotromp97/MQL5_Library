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

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class ObjectStyle
  {
public:
   //string            objectType;
   color             bgColor;
   int               lineThickness;
   color             lineColor;
   ENUM_LINE_STYLE   lineStyle;
                     ObjectStyle()
     {
      bgColor = clrGray;
      lineThickness = 1;
      lineColor = clrBlack;
      lineStyle = STYLE_SOLID;
     }
                     ObjectStyle(color _bgColor, int _lineThickness = 1, color _lineColor = clrBlack)
     {
      bgColor = _bgColor;
      lineThickness = lineThickness;
      lineColor = _lineColor;
      lineStyle = STYLE_SOLID;
     }

   void              LogStyleFailure(string op, string objectName, int error)
     {
      LogEvent ev = Logger.Error("Gui", "object_failed");
      ev.Str("op", op);
      ev.Str("name", objectName);
      ev.Int("error", error);
      ev.Emit();
     }

   bool              Apply(string objectName)
     {
      if(!ObjectSetInteger(0, objectName, OBJPROP_BGCOLOR, bgColor))
        {
         LogStyleFailure("apply_style", objectName, GetLastError());
         return false;
        }
      if(!ObjectSetInteger(0, objectName, OBJPROP_WIDTH, lineThickness))
        {
         LogStyleFailure("apply_style", objectName, GetLastError());
         return false;
        }
      if(!ObjectSetInteger(0, objectName, OBJPROP_BORDER_COLOR, lineColor))
        {
         LogStyleFailure("apply_style", objectName, GetLastError());
         return false;
        }
      if(!ObjectSetInteger(0, objectName, OBJPROP_STYLE, lineStyle))
        {
         LogStyleFailure("apply_style", objectName, GetLastError());
         return false;
        }
      return true;
     }

   bool              SetLineStyle(string objectName, ENUM_LINE_STYLE _lineStyle)
     {
      lineStyle = _lineStyle;
      if(!ObjectSetInteger(0, objectName, OBJPROP_STYLE, lineStyle))
        {
         LogStyleFailure("set_line_style", objectName, GetLastError());
         return false;
        }
      return true;
     }
     
   bool              SetBgColor(string objectName, color _bgColor)
     {
      bgColor = _bgColor;
      if(!ObjectSetInteger(0, objectName, OBJPROP_BGCOLOR, bgColor))
        {
         LogStyleFailure("set_bg_color", objectName, GetLastError());
         return false;
        }
      return true;
     }
   bool              SetLineThickness(string objectName, int _lineThickness)
     {
      lineThickness = lineThickness;
      if(!ObjectSetInteger(0, objectName, OBJPROP_WIDTH, lineThickness))
        {
         LogStyleFailure("set_line_thickness", objectName, GetLastError());
         return false;
        }
      return true;
     }
   bool              SetLineColor(string objectName, color _lineColor)
     {
      lineColor = _lineColor;
      if(!ObjectSetInteger(0, objectName, OBJPROP_BORDER_COLOR, lineColor))
        {
         LogStyleFailure("set_line_color", objectName, GetLastError());
         return false;
        }
      return true;
     }
  };
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
ObjectStyle objectDefaultGray();
ObjectStyle objectDefaultDarkGray(clrDarkGray, 1, clrBlack);
ObjectStyle objectDefaultWhite(clrWhite, 1, clrBlack);
ObjectStyle objectDefaultGreen(clrGreen, 1, clrBlack);
ObjectStyle objectDefaultRed(clrRed, 1, clrBlack);
//+------------------------------------------------------------------+
