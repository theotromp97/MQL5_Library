//+------------------------------------------------------------------+
//|                                                 TradeBasket.mqh |
//|                                                             Theo |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

#ifndef MQL5_LIBRARY_TRADE_BASKET_MQH
#define MQL5_LIBRARY_TRADE_BASKET_MQH

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
#include <MQL5_Library\Trade\Trade.mqh>
#include <MQL5_Library\TradeBasket\TradeBasketClasses.mqh>
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
string TradeBasketStatusName(TradeBasketStatus value)
  {
   switch(value)
     {
      case BasketStatus_Pending:       return "pending";
      case BasketStatus_PartialFilled: return "partial_filled";
      case BasketStatus_Filled:        return "filled";
      case BasketStatus_Closed:        return "closed";
      case BasketStatus_Cancelled:     return "cancelled";
     }
   return "none";
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class TradeBasket
  {
private:
   CTrade           *tradeManager;
   Trade             tradeArray[];
   TradeDirection    direction;
   TradeBasketStatus status;
   TradeBasketStatus lastStatus;
   double            sharedTakeProfit;
   double            sharedStopLoss;
   bool              sharedTPSet;
   bool              sharedSLSet;
   void              Init();
   void              UpdateStatus();
   bool              ApplyTakeProfitToAll();
   bool              ApplyStopLossToAll();

public:
                     TradeBasket(CTrade &_tradeManager)
     {
      Init();
      tradeManager = GetPointer(_tradeManager);
     }
                     TradeBasket() {Init();}

   void              SetTradeManager(CTrade *_tradeManager) { tradeManager = _tradeManager; }

   bool              IsLong() { return direction == DirectionLong; }
   bool              IsShort() { return direction == DirectionShort; }

   bool              IsNone() { return status == BasketStatus_None; }
   bool              IsPending() { return status == BasketStatus_Pending; }
   bool              IsOpened() { return IsPending(); }
   bool              IsPartialFilled() { return status == BasketStatus_PartialFilled; }
   bool              IsFilled() { return status == BasketStatus_Filled; }
   bool              IsCancelled() { return status == BasketStatus_Cancelled; }
   bool              IsClosed() { return status == BasketStatus_Closed; }

   bool              IsPartialFilledOS() { return status == BasketStatus_PartialFilled && lastStatus != status; }
   bool              IsFilledOS() { return status == BasketStatus_Filled && lastStatus != status; }
   bool              IsCancelledOS() { return status == BasketStatus_Cancelled && lastStatus != status; }
   bool              IsPendingOS() { return status == BasketStatus_Pending && lastStatus != status; }
   bool              IsOpenedOS() { return IsPendingOS(); }
   bool              IsClosedOS() { return status == BasketStatus_Closed && lastStatus != status; }

   int               GetTotalTrades() {return ArraySize(tradeArray);}
   int               GetTradeCountByStatus(TradeStatus _status);
   double            GetTotalVolume();
   double            GetTotalVolumeFilled();
   double            GetAverageEntry();
   double            GetRealizedPNL();
   double            GetUnrealizedPNL();
   double            GetTotalPNL();
   double            GetSharedTakeProfit() { return sharedTakeProfit; }
   double            GetSharedStopLoss() { return sharedStopLoss; }

   bool              AddTrade(Trade &t)
     {
      AddArray(tradeArray, t);
      if(ArraySize(tradeArray) == 1)
         direction = t.direction;

      bool ok = true;
      if(!sharedTPSet && t.takeProfit != 0.0)
        {
         sharedTakeProfit = t.takeProfit;
         sharedTPSet = true;
         ok = ApplyTakeProfitToAll() && ok;
        }
      else if(sharedTPSet)
        {
         if(!t.SetTakeProfitAbs(sharedTakeProfit))
            ok = false;
        }

      if(!sharedSLSet && t.stopLoss != 0.0)
        {
         sharedStopLoss = t.stopLoss;
         sharedSLSet = true;
         ok = ApplyStopLossToAll() && ok;
        }
      else if(sharedSLSet)
        {
         if(!t.SetStopLossAbs(sharedStopLoss))
            ok = false;
        }

      LogEvent ev = Logger.Debug("TradeBasket", "trade_added");
      ev.Int("ticket", (long)t.ticketID);
      ev.Emit();
      return ok;
     }

   bool              RemoveTrade(Trade &t)
     {
      // find and remove trade
      for(int i = 0; i < ArraySize(tradeArray); i++)
        {
         if(tradeArray[i].ticketID == t.ticketID)
           {
            ArrayRemove(tradeArray, i, 1);
            LogEvent ev = Logger.Debug("TradeBasket", "trade_removed");
            ev.Int("ticket", (long)t.ticketID);
            ev.Emit();
            return true;
           }
        }
      return false;
     }

   void              Update()
     {
      // Update all trades in list
      for(int i = 0; i < ArraySize(tradeArray); i++)
        {
         tradeArray[i].Update();
        }

      // Any member closed -> close the rest as one unit
      bool anyClosed = false;
      for(int i = 0; i < ArraySize(tradeArray); i++)
        {
         if(tradeArray[i].IsClosed())
           {
            anyClosed = true;
            break;
           }
        }
      if(anyClosed)
        {
         CloseAll();
         return;
        }
      UpdateStatus();
     }

   bool              SetTakeProfit(double _takeProfitAbs)
     {
      sharedTakeProfit = _takeProfitAbs;
      sharedTPSet = true;
      return ApplyTakeProfitToAll();
     }
   bool              SetStopLoss(double _stopLossAbs)
     {
      sharedStopLoss = _stopLossAbs;
      sharedSLSet = true;
      return ApplyStopLossToAll();
     }
   bool              setTakeProfit(double _takeProfitAbs)
     {
      return SetTakeProfit(_takeProfitAbs);
     }
   // TODO: automatic retry of a failed close is intentionally not implemented in v1;
   // caller re-invokes CloseAll() after checking the returned false.
   bool              CloseAll()
     {
      bool ok = true;
      int closedCount = 0;
      int cancelledCount = 0;
      for(int i = 0; i < ArraySize(tradeArray); i++)
        {
         if(tradeArray[i].IsFilled())
           {
            if(tradeArray[i].Close())
               closedCount++;
            else
               ok = false;
           }
         else if(tradeArray[i].IsPending())
           {
            if(tradeArray[i].Cancel())
               cancelledCount++;
            else
               ok = false;
           }
        }
      LogEvent ev = Logger.Info("TradeBasket", "close_all");
      ev.Bool("ok", ok, true);
      ev.Int("closed", closedCount);
      ev.Int("cancelled", cancelledCount);
      ev.Emit();
      UpdateStatus();
      return ok;
     }
   bool              CancelOpenTrades()
     {
      bool ok = true;
      for(int i = 0; i < ArraySize(tradeArray); i++)
        {
         if(tradeArray[i].IsPending())
           {
            if(!tradeArray[i].Cancel())
              {
               LogEvent ev = Logger.Error("TradeBasket", "cancel_open_failed");
               ev.Int("ticket", (long)tradeArray[i].ticketID);
               ev.Int("retcode", tradeArray[i].LastRetcode());
               ev.Str("retcode_desc", tradeArray[i].LastRetcodeDescription());
               ev.Emit();
               ok = false;
              }
           }
        }
      return ok;
     }
  };

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool TradeBasket::ApplyTakeProfitToAll()
  {
   bool ok = true;
   for(int i = 0; i < ArraySize(tradeArray); i++)
     {
      if(!tradeArray[i].SetTakeProfitAbs(sharedTakeProfit))
         ok = false;
     }
   return ok;
  }

bool TradeBasket::ApplyStopLossToAll()
  {
   bool ok = true;
   for(int i = 0; i < ArraySize(tradeArray); i++)
     {
      if(!tradeArray[i].SetStopLossAbs(sharedStopLoss))
         ok = false;
     }
   return ok;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void TradeBasket::UpdateStatus()
  {
   TradeBasketStatus from = status;
   int pendingCount = 0, filledCount = 0, closedCount = 0, cancelledCount = 0;
   int total = ArraySize(tradeArray);

   for(int i = 0; i < total; i++)
     {
      switch(tradeArray[i].status)
        {
         case Status_Pending:
            pendingCount++;
            break;
         case Status_Filled:
            filledCount++;
            break;
         case Status_Closed:
            closedCount++;
            break;
         case Status_Cancelled:
            cancelledCount++;
            break;
        }
     }

   if(total == 0)
      status = BasketStatus_None;
   else if(cancelledCount == total)
      status = BasketStatus_Cancelled;
   else if(pendingCount == 0 && filledCount == 0)
      status = BasketStatus_Closed;
   else if(pendingCount > 0 && filledCount == 0)
      status = BasketStatus_Pending;
   else if(pendingCount > 0 && filledCount > 0)
      status = BasketStatus_PartialFilled;
   else
      status = BasketStatus_Filled;

   lastStatus = from;

   if(status != from)
     {
      bool closing = (status == BasketStatus_Closed);
      LogEvent ev = Logger.Info("TradeBasket", closing ? "closed" : "basket_status_changed");
      if(closing)
         ev.Rollup(true);
      ev.Str("from", TradeBasketStatusName(from));
      ev.Str("to", TradeBasketStatusName(status));
      ev.Int("pending", pendingCount);
      ev.Int("filled", filledCount);
      ev.Int("closed", closedCount);
      ev.Int("cancelled", cancelledCount);
      ev.Emit();
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double TradeBasket::GetTotalVolume()
  {
   double totalVolume = 0;

   for(int i = 0; i < ArraySize(tradeArray); i++)
     {
      totalVolume += tradeArray[i].totalVolume;
     }

   return totalVolume;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double TradeBasket::GetTotalVolumeFilled()
  {
   double totalVolume = 0;

   for(int i = 0; i < ArraySize(tradeArray); i++)
     {
      if(tradeArray[i].status == Status_Filled)
         totalVolume += tradeArray[i].totalVolume;
     }

   return totalVolume;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double TradeBasket::GetAverageEntry()
  {
   double totalEntry = 0;
   double totalVolume = 0;

   for(int i = 0; i < ArraySize(tradeArray); i++)
     {
      if(tradeArray[i].totalVolume > 0.0)
        {
         totalEntry += tradeArray[i].averageEntry * tradeArray[i].totalVolume;
         totalVolume += tradeArray[i].totalVolume;
        }
     }

   if(totalVolume <= 0.0)
      return 0.0;
   return totalEntry / totalVolume;
  }

double TradeBasket::GetRealizedPNL()
  {
   double pnl = 0.0;
   for(int i = 0; i < ArraySize(tradeArray); i++)
      pnl += tradeArray[i].realizedPNL;
   return pnl;
  }

double TradeBasket::GetUnrealizedPNL()
  {
   double pnl = 0.0;
   for(int i = 0; i < ArraySize(tradeArray); i++)
      pnl += tradeArray[i].unrealizedPNL;
   return pnl;
  }

double TradeBasket::GetTotalPNL()
  {
   double pnl = 0.0;
   for(int i = 0; i < ArraySize(tradeArray); i++)
      pnl += tradeArray[i].totalPNL;
   return pnl;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int TradeBasket::GetTradeCountByStatus(TradeStatus _status)
  {
   int count = 0;
   for(int i = 0; i < ArraySize(tradeArray); i++)
      if(tradeArray[i].status == _status)
         count++;
   return count;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void TradeBasket::Init()
  {
   tradeManager = NULL;
   status = BasketStatus_None;
   lastStatus = BasketStatus_None;
   direction = DirectionLong;
   sharedTakeProfit = 0.0;
   sharedStopLoss = 0.0;
   sharedTPSet = false;
   sharedSLSet = false;
   ArrayResize(tradeArray, 0);
  }
//+------------------------------------------------------------------+

#endif
