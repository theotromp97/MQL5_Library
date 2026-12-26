//+------------------------------------------------------------------+
//|                                                       Button.mqh |
//|                                  Copyright 2025, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2025, MetaQuotes Ltd."
#property link      "https://www.mql5.com"


#include <MQL5_Library\Gui\ObjectStyle.mqh>
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
interface   iGuiObject
  {
   bool              Create();
   bool              Delete();
   bool              Hide();
   bool              Show();
   bool              ApplyObjectStyle();
   bool              Move(int _relX, int _relY);
   bool              SetPosition(int _x, int _y);
   bool              SetPosition(double _y);
   bool              SetWidth(int _width);
   bool              SetHeight(int _height);
   //bool              SetAbsolutePositionToRelative(int _x, int _y);
   
   int               GetX();
   int               GetY();
   int               GetWidth();
   int               GetHeight();
   ENUM_OBJECT       GetObjectType();
  };
//+------------------------------------------------------------------+
