//+------------------------------------------------------------------+
//|                                                       Button.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#include <MQL5_Library\Gui\GuiTextObject.mqh>

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Rectangle : public GuiObject
  {
public:
                     Rectangle(){}
                     Rectangle(string _name, int _x, int _y, int _width, int _height) :
                     GuiObject(_name, _x, _y, _width, _height, OBJ_RECTANGLE_LABEL)
     {
     objectStyle = objectDefaultGray;
     }
   bool              Create() override
      {  
      if(created)
         return true;
      if(!ObjectCreate(0, name, objectType, 0, 0, 0))
        {
         LogObjectFailure("create_rectangle");
         return(false);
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
      if(!ObjectSetInteger(0, name, OBJPROP_FILL,true))
        {
         LogObjectFailure("set_fill");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_ZORDER,-1))
        {
         LogObjectFailure("set_zorder");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_STYLE,STYLE_SOLID))
        {
         LogObjectFailure("set_style");
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT))
        {
         LogObjectFailure("set_border_type");
         return false;
        }
      // Apply styles
      if(!objectStyle.Apply(name))
         return false;
    
      visible = true;
      created = true;
      LogObjectEvent("object_created");
      return true;
     }

  };