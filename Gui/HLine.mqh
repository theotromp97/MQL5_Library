//+------------------------------------------------------------------+
//|                                                       Button.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include <MQL5_Library\Gui\GuiObject.mqh>

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Hline : public GuiObject
  {
public:
                     Hline() {}
                     Hline(string _name, double _y_price):
                     GuiObject(_name, 0, _y_price, 0, 0.0, OBJ_HLINE)
     {}

   //+------------------------------------------------------------------+
   bool              Create() override
     {
      if(created)
         return true;
      if(!ObjectCreate(0, name, objectType, 0, 0, y_start, x_end, y_end))
        {
         LogObjectFailure("create_hline");
         return false;
        }
      ApplyObjectStyle();
      visible = true;
      created = true;
      LogObjectEvent("object_created");
      return true;
     }
   bool              ApplyObjectStyle() override
     {
      if(!objectStyle.Apply(name))
         return false;

      // HLine line color is set by Color instead of background color
      if(!ObjectSetInteger(0, name, OBJPROP_COLOR, objectStyle.bgColor))
        {
         LogObjectFailure("set_color");
         return false;
        }
      return true;
     }
  };

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+



//+------------------------------------------------------------------+
