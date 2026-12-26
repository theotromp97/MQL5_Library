//+------------------------------------------------------------------+
//|                                                    GuiObject.mqh |
//|                                  Copyright 2024, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024, MetaQuotes Ltd."
#property link      "https://www.mql5.com"

#include <MQL5_Library\Gui\Interfaces\iGuiObject.mqh>
#include <MQL5_Library\Gui\ObjectStyle.mqh>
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
            Print(StringFormat("Cannot Delete %s.", name));
            return false;
           }
        }
      created = false;
      return true;
     }

   void              SetObjectStyle(ObjectStyle &_objectStyle)
     {
      objectStyle = _objectStyle;
      
      if(created)
        {
        objectStyle.Apply(name);
        }
     }

   bool              Show()
     {
      return Create();
     }

   bool              Hide()
     {
      if(!created)
         return true;
      if(!ObjectDelete(0, name))
        {
         Print(StringFormat("Cannot hide/Delete %s.", name));
         return false;
        }

      created = false;
      return true ;
     }

   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool              ApplyObjectStyle()
     {
      if(!created)
         return false;
      return objectStyle.Apply(name);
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
         return false;
      if(! ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y + _relY))
         return false;
      x = x + _relX;
      y = y + _relY;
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
         return false;
      if(!ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y))
         return false;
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
         return false;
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
         return false;
      width = _width;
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
         return false;
      height = height;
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
