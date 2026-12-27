//+------------------------------------------------------------------+
//|                                                 TradeClasses.mqh |
//|                                                             Theo |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

#ifndef MQL5_LIBRARY_TRADE_CLASSES_MQH
#define MQL5_LIBRARY_TRADE_CLASSES_MQH

enum TradeStatus
  {
   Status_None,
   Status_Pending,
   Status_Filled,
   Status_Closed,
   Status_Cancelled
  };

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+


enum TradeDirection
  {
   DirectionLong,
   DirectionShort,
  };



//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Exit
  {
private:



public:
   ulong             ticket;
   double            volume;
   double            price;
   double            profit;
   double            commission;
   double            swap;
   long              positionID;
   datetime          time;
                     Exit()
     {
      ticket = 0;
      volume = 0.0;
      price = 0.0;
      profit = 0.0;
      commission = 0.0;
      swap = 0.0;
      positionID = 0;
      time = 0;
     }
   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
                     Exit(ulong _ticket)
     {
      ticket = _ticket;
      volume = 0.0;
      price = 0.0;
      profit = 0.0;
      commission = 0.0;
      swap = 0.0;
      positionID = 0;
      time = 0;
      if(HistoryDealSelect(ticket))
        {
         price = HistoryDealGetDouble(ticket, DEAL_PRICE);
         volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);
         positionID = HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
         profit = HistoryDealGetDouble(ticket, DEAL_PROFIT);
         commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
         swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
         time = (datetime) HistoryDealGetInteger(ticket, DEAL_TIME);
        }
     }
   double            NetProfit() { return profit + commission + swap; }
  };
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Entry
  {
private:



public:
   ulong             ticket;
   double            volume;
   double            price;
   double            commission;
   double            swap;
   long              positionID;
   datetime          time;
                     Entry()
     {
      ticket = 0;
      volume = 0.0;
      price = 0.0;
      commission = 0.0;
      swap = 0.0;
      positionID = 0;
      time = 0;
     }
                     Entry(double _volume, double _price, datetime _time)
     {
      ticket = 0;
      volume = _volume;
      price = _price;
      commission = 0.0;
      swap = 0.0;
      positionID = 0;
      time = _time;
     }
                     Entry(ulong _ticket)
     {
      ticket = _ticket;
      volume = 0.0;
      price = 0.0;
      commission = 0.0;
      swap = 0.0;
      positionID = 0;
      time = 0;
      if(HistoryDealSelect(ticket))
        {
         volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);
         price = HistoryDealGetDouble(ticket, DEAL_PRICE);
         commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
         swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
         positionID = HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
         time = (datetime) HistoryDealGetInteger(ticket, DEAL_TIME);
        }
     }
   void              SetPositionID(long _positionID)
     {
      positionID = _positionID;
     }
   double            NetCost() { return commission + swap; }
  };

#endif
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
