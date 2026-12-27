//+------------------------------------------------------------------+
//|                                                    GuiObject.mqh |
//|                                  Copyright 2024, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024, MetaQuotes Ltd."
#property link      "https://www.mql5.com"

#include <MQL5_Library\Gui\Interfaces\iGuiObject.mqh>
#include <MQL5_Library\Gui\ObjectStyle.mqh>
#include <MQL5_Library\Logging\Logger.mqh>
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+



//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class GuiObject : public iGuiObject
  {
public:
   string            name;
   int               x, y, width, height;
   datetime          x_start, x_end;
   double            y_start, y_end;
   bool              created, visible;
   ENUM_OBJECT       objectType;
   ObjectStyle       objectStyle;
                     GuiObject() {}
                     GuiObject(string _name, int _x, int _y, int _width, int _height, ENUM_OBJECT _objectType)
     {
      name = _name;
      x = _x;
      y = _y;
      width = _width;
      height = _height;
      objectType = _objectType;
      objectStyle = objectDefaultGray;
      created = false;
      visible = false;
     }

                     GuiObject(string _name, datetime _x_start, double _y_start, datetime _x_end, double _y_end, ENUM_OBJECT _objectType)
     {
      name = _name;
      x_start = _x_start;
      x_end   = _x_end;
      y_start = _y_start;
      y_end   = _y_end;

      objectType = _objectType;
      objectStyle = objectDefaultGray;
      created = false;
      visible = false;
     }


   ENUM_OBJECT       GetObjectType()
     {
      return objectType;
     }

   //+------------------------------------------------------------------+
   //| Logging helpers                                                  |
   //+------------------------------------------------------------------+
   void              LogObjectEvent(string eventName)
     {
      LogEvent ev = Logger.Debug("Gui", eventName);
      ev.Str("name", name);
      ev.Emit();
     }

   void              LogObjectFailure(string op, int error = -1)
     {
      if(error < 0)
         error = GetLastError();
      LogEvent ev = Logger.Error("Gui", "object_failed");
      ev.Str("op", op);
      ev.Str("name", name);
      ev.Int("error", error);
      ev.Emit();
     }

   virtual bool              Create()
     {
      return false;
     }

   bool              Delete()
     {
      if(created)
        {
         if(!ObjectDelete(0, name))
           {
            LogObjectFailure("delete");
            return false;
           }
         created = false;
         LogObjectEvent("object_deleted");
        }
      return true;
     }

   void              SetObjectStyle(ObjectStyle &_objectStyle)
     {
      objectStyle = _objectStyle;
      
      if(created)
        {
        if(objectStyle.Apply(name))
           LogObjectEvent("object_styled");
        }
     }

   bool              Show()
     {
      if(!Create())
         return false;
      LogObjectEvent("object_shown");
      return true;
     }

   bool              Hide()
     {
      if(!created)
         return true;
      if(!ObjectDelete(0, name))
        {
         LogObjectFailure("hide");
         return false;
        }

      created = false;
      LogObjectEvent("object_hidden");
      return true ;
     }

   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool              ApplyObjectStyle()
     {
      if(!created)
         return false;
      if(!objectStyle.Apply(name))
         return false;
      LogObjectEvent("object_styled");
      return true;
     }
   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool              Move(int _relX, int _relY)
     {
      if(!created)
        {
         x = x + _relX;
         y = y + _relY;
         return false;
        }
      if(!ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x + _relX))
        {
         LogObjectFailure("move");
         return false;
        }
      if(! ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y + _relY))
        {
         LogObjectFailure("move");
         return false;
        }
      x = x + _relX;
      y = y + _relY;
      LogEvent ev = Logger.Debug("Gui", "object_moved");
      ev.Str("name", name);
      ev.Int("x", x);
      ev.Int("y", y);
      ev.Emit();
      return true;
     }


   bool              SetPosition(int _x, int _y)
     {
      if(!created)
        {
         x = _x;
         y = _y;
         return true;
        }

      x = _x;
      y = _y;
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
      LogEvent ev = Logger.Debug("Gui", "object_moved");
      ev.Str("name", name);
      ev.Int("x", x);
      ev.Int("y", y);
      ev.Emit();
      return true;
     }


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

   bool              SetPosition(double _y)
     {
      if(!created)
        {
         y_start = _y;
         y_end = _y;
         return true;
        }

      y_start = _y;
      y_end = _y;
      if(!ObjectSetDouble(0, name, OBJPROP_PRICE, _y))
        {
         LogObjectFailure("set_position");
         return false;
        }
      LogEvent ev = Logger.Debug("Gui", "object_moved");
      ev.Str("name", name);
      ev.Num("price", _y, _Digits + 1);
      ev.Emit();
      return true;
     }
   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool                 SetWidth(int _width)
     {
      if(!created)
         return false;

      if(!ObjectSetInteger(0, name, OBJPROP_XSIZE, _width))
        {
         LogObjectFailure("set_width");
         return false;
        }
      width = _width;
      LogEvent ev = Logger.Debug("Gui", "object_styled");
      ev.Str("name", name);
      ev.Int("width", width);
      ev.Emit();
      return true;
     }
   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool              SetHeight(int _height)
     {
      if(!created)
         return false;

      if(!ObjectSetInteger(0, name, OBJPROP_YSIZE, _height))
        {
         LogObjectFailure("set_height");
         return false;
        }
      height = height;
      LogEvent ev = Logger.Debug("Gui", "object_styled");
      ev.Str("name", name);
      ev.Int("height", _height);
      ev.Emit();
      return true;
     }
   //+------------------------------------------------------------------+
   //|    Set position from declaration to relative positions, by adding the base position |
   //+------------------------------------------------------------------+

   //bool              SetAbsolutePositionToRelative(int _x, int _y)
   //  {
   //   // Delete the object if already created to prevent double creation
   //   Delete();
   //  x = x + _x;
   //  y = y + _y;
   //   return true;
   //  }

   int               GetX()         { return x;       }
   int               GetY()         { return y;       }
   int               GetWidth()     { return width;   }
   int               GetHeight()    { return height;  }
  };



//+------------------------------------------------------------------+
