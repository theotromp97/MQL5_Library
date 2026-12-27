//+------------------------------------------------------------------+
//|                                                        Trade.mqh |
//|                                                             Theo |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

#ifndef MQL5_LIBRARY_TRADE_MQH
#define MQL5_LIBRARY_TRADE_MQH

#include <Trade\Trade.mqh>
#include <MQL5_Library\Trade\TradeClasses.mqh>
#include <MQL5_Library\Trade\Interfaces\iTrade.mqh>
#include <MQL5_Library\HelpFunctions.mqh>
#include <MQL5_Library\Gui\Arrow.mqh>
#include <MQL5_Library\Logging\Logger.mqh>


//+------------------------------------------------------------------+
//| Logging helpers                                                  |
//+------------------------------------------------------------------+
string TradeStatusName(TradeStatus value)
  {
   switch(value)
     {
      case Status_Pending:   return "pending";
      case Status_Filled:    return "filled";
      case Status_Closed:    return "closed";
      case Status_Cancelled: return "cancelled";
     }
   return "none";
  }

string TradeDirectionName(TradeDirection value)
  {
   return (value == DirectionLong) ? "long" : "short";
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class Trade : public iTrade
  {
private:
   CTrade           *tradeManager;
   TradeStatus       lastStatus;
   ulong             lastDealID;

   void              Init();
   void              ResetTracking();
   void              SyncBroker();
   void              SyncDeals();
   bool              EntryExists(ulong dealTicket);
   bool              ExitExists(ulong dealTicket);
   bool              HasDealHistory();
   void              FindPositionFromOrderHistory();
   void              ResolvePositionFromDeal(ulong dealTicket);
   void              CalculatePNL();

   int               PriceDigits();
   bool              GetClosedOutcome(double &exitPrice, double &realized);
   void              LogStatusChange(TradeStatus from, TradeStatus to, string eventName, string orderType = "");
   void              LogOperationError(string eventName, string op, string orderType = "", double volume = 0.0, double price = 0.0);
   void              LogPartialClosed(double volume);
   void              LogEntryAdded(double volume, double price, datetime time);
   void              LogExitAdded(ulong dealTicket, double volume, double price, double profit, datetime time);

   bool              SetLimit(double _volume, double _entry);
   bool              SetMarket(double _volume);
   Arrow             arrowArray[];

public:
   string            symbol;
   TradeDirection    direction;
   TradeStatus       status;

   ulong             ticketID;
   ulong             positionID;
   double            totalVolume;
   double            averageEntry;
   double            averageExit;
   double            takeProfit;
   double            stopLoss;
   double            realizedPNL;
   double            unrealizedPNL;
   double            totalPNL;
   Exit              exits[];
   Entry             entries[];

   bool              IsLong() { return direction == DirectionLong;}
   bool              IsShort() { return direction == DirectionShort;}

   bool              IsFilled() {return status == Status_Filled;}
   bool              IsCancelled() {return status == Status_Cancelled;}
   bool              IsPending() {return status == Status_Pending;}
   bool              IsOpened() {return IsPending();}
   bool              IsClosed() {return status == Status_Closed;}
   bool              IsNone()   {return status == Status_None;}

   bool              IsFilledOS() {return status == Status_Filled && lastStatus != status;}
   bool              IsCancelledOS() {return status == Status_Cancelled && lastStatus != status;}
   bool              IsPendingOS() {return status == Status_Pending && lastStatus != status;}
   bool              IsOpenedOS() {return IsPendingOS();}
   bool              IsClosedOS() {return status == Status_Closed && lastStatus != status;}
   double            GetLastClosePNL(int offset);
   long              LastRetcode() { return (tradeManager == NULL) ? 0 : (long)tradeManager.ResultRetcode(); }
   string            LastRetcodeDescription() { return (tradeManager == NULL) ? "" : tradeManager.ResultRetcodeDescription(); }
   void              SetTradeManager(CTrade *_tradeManager) { tradeManager = _tradeManager; }

   bool              SetStopOrder(string _symbol, TradeDirection _direction, double _volume, double _entry, double _takeProfit=0.0, double _stopLoss = 0.0);
   bool              SetTakeProfitAbs(double absTakeProfit);
   bool              SetTakeProfitRel(double relTakeProfit);
   bool              SetStopLossAbs(double absStopLoss);
   bool              SetStopLossRel(double relStopLoss);
   bool              Close();
   bool              Cancel();
   bool              ClosePartial(double _volume);

   static TradeDirection   OppositeDirection(TradeDirection dir)
     {
      if(dir == DirectionLong)
         return DirectionShort;
      else
         return DirectionLong;
     }

   double            GetLastExitPrice()
     {
      if(ArraySize(exits) <= 0)
         return 0.0;
      return exits[ArraySize(exits) - 1].price;
     }

                     Trade() {Init();}
                     Trade(CTrade& _tradeManager)
     {
      Init();
      tradeManager = GetPointer(_tradeManager);
     };

   //+------------------------------------------------------------------+
   //|                                                                  |
   //+------------------------------------------------------------------+
   bool              Enter(string _symbol, TradeDirection _direction, double _volume, double _entry, double _takeProfit=0.0, double _stopLoss = 0.0)
     {
      symbol = _symbol;
      direction = _direction;

      stopLoss = _stopLoss;
      takeProfit = _takeProfit;

      // Determine Bid / Ask price
      // Open new limit if price is below / above bid / ask
      double _currentPrice = 0.0;
      if(IsLong())
        {
         _currentPrice = SymbolInfoDouble(symbol, SYMBOL_ASK);
         if(_currentPrice <= _entry)
            return SetMarket(NormalizeDouble(_volume, 2));
         else
            return SetLimit(NormalizeDouble(_volume, 2), _entry);
        }
      else
        {
         _currentPrice = SymbolInfoDouble(symbol, SYMBOL_BID);
         if(_currentPrice >= _entry)
            return SetMarket(NormalizeDouble(_volume, 2));
         else
            return SetLimit(NormalizeDouble(_volume, 2), _entry);
        }
     }

   void              Update()
     {
      TradeStatus from = status;
      SyncBroker();
      SyncDeals();
      CalculatePNL();

      if(status != from)
         LogStatusChange(from, status, status == Status_Closed ? "closed" : "status_changed");

      // remember previous status so Is...OS() predicates are true for one Update after a transition
      lastStatus = from;
     }

   bool              Draw()
     {

      // Check closed oneshot to prevent redrawing of finished trades
      if(IsClosedOS())
        {
         // Delete Old (oneshot)
         for(int i=0;i<ArraySize(arrowArray);i++)
           {
            if(!arrowArray[i].Delete())
               return false;
           }
         // Create new (oneShot)
         if(ArraySize(exits) > 0)
           {
            for(int i=0; i<ArraySize(entries); i++)
              {
               Arrow a = new Arrow(StringFormat("Entry %s", (string)ticketID), entries[i].time, entries[i].price, exits[0].time, exits[0].price);
               a.Create();
               AddArray(arrowArray, a);
              }
           }
         return true;
        }
      if(IsFilled())
        {
         // Delete old
         for(int i=0;i<ArraySize(arrowArray);i++)
           {
            if(!IsClosed())
              {
               if(!arrowArray[i].Delete())
                  return false;
               RemoveFromArray(arrowArray, i);
              }
           }
         // Create new
         for(int i=0; i<ArraySize(entries); i++)
           {
            if(IsFilled())
              {
               double currentPrice = SymbolInfoDouble(symbol, SYMBOL_ASK);
               Arrow a = new Arrow(StringFormat("Entry %s", (string)ticketID), entries[i].time, entries[i].price, TimeCurrent(), currentPrice);
               a.Create();
               AddArray(arrowArray, a);
              }
           }
        }
      return true;
     }

  };



//+------------------------------------------------------------------+
bool              Trade::SetLimit(double _volume, double _entry)
  {
   if(tradeManager == NULL)
     {
      LogOperationError("order_failed", "limit", "limit", _volume, _entry);
      return false;
     }
   ResetTracking();
   bool ok = false;
   bool isLong = IsLong();
   if(isLong)
      ok = tradeManager.BuyLimit(_volume, _entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   else
      ok = tradeManager.SellLimit(_volume, _entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0);

   if(ok)
     {
      ticketID = tradeManager.ResultOrder();
      lastDealID = tradeManager.ResultDeal();
      averageEntry = _entry;
      totalVolume = 0.0;
      status = Status_Pending;
      LogStatusChange(Status_None, status, "order_placed", "limit");
      return true;
     }
   LogOperationError("order_failed", isLong ? "buy_limit" : "sell_limit", "limit", _volume, _entry);
   return false;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetMarket(double _volume)
  {
   if(tradeManager == NULL)
     {
      LogOperationError("order_failed", "market", "market", _volume);
      return false;
     }
   ResetTracking();
   bool ok = false;
   bool isLong = IsLong();
   if(isLong)
      ok = tradeManager.Buy(_volume, symbol, 0.0, stopLoss, takeProfit);
   else
      ok = tradeManager.Sell(_volume, symbol, 0.0, stopLoss, takeProfit);

   if(ok)
     {
      ticketID = tradeManager.ResultOrder();
      lastDealID = tradeManager.ResultDeal();
      ResolvePositionFromDeal(lastDealID);
      double dealVol = tradeManager.ResultVolume();
      double dealPrice = tradeManager.ResultPrice();
      if(dealVol > 0.0)
        {
         totalVolume = dealVol;
         averageEntry = dealPrice;
        }
      if(positionID != 0 && PositionSelectByTicket(positionID))
        {
         totalVolume = PositionGetDouble(POSITION_VOLUME);
         averageEntry = PositionGetDouble(POSITION_PRICE_OPEN);
        }
      status = Status_Filled;
      LogStatusChange(Status_None, status, "market_filled", "market");
      SyncDeals();
      CalculatePNL();
      return true;
     }
   LogOperationError("order_failed", isLong ? "buy" : "sell", "market", _volume);
   return false;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool              Trade::SetStopOrder(string _symbol, TradeDirection _direction, double _volume, double _entry, double _takeProfit=0.0, double _stopLoss = 0.0)
  {
   if(tradeManager == NULL)
     {
      LogOperationError("order_failed", "stop", "stop", _volume, _entry);
      return false;
     }
   symbol = _symbol;
   direction = _direction;
   double entry = _entry;
   double volume = NormalizeDouble(_volume, 2);
   stopLoss = _stopLoss;
   takeProfit = _takeProfit;
   ResetTracking();

   bool ok = false;
   bool isLong = IsLong();
   if(isLong)
      ok = tradeManager.BuyStop(volume, entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   else
      ok = tradeManager.SellStop(volume, entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0);

   if(ok)
     {
      ticketID = tradeManager.ResultOrder();
      lastDealID = tradeManager.ResultDeal();
      averageEntry = entry;
      totalVolume = 0.0;
      status = Status_Pending;
      LogStatusChange(Status_None, status, "order_placed", "stop");
      return true;
     }

   LogOperationError("order_failed", isLong ? "buy_stop" : "sell_stop", "stop", volume, entry);
   return false;
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
bool Trade::Cancel()
  {
   if(!IsPending())
     {
      LogOperationError("cancel_failed", "cancel");
      return false;
     }
   if(tradeManager == NULL || !tradeManager.OrderDelete(ticketID))
     {
      LogOperationError("cancel_failed", "cancel");
      return false;
     }
   TradeStatus from = status;
   status = Status_Cancelled;
   LogStatusChange(from, status, "cancelled");
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
// TODO: automatic retry of a failed close is intentionally not implemented in v1;
// caller re-invokes Close() after checking the returned false.
bool Trade::Close()
  {
   if(IsPending())
      return Cancel();
   if(!IsFilled())
     {
      LogOperationError("close_failed", "close", "", totalVolume, averageEntry);
      return false;
     }

   ulong closeTicket = (positionID != 0) ? positionID : ticketID;
   TradeStatus from = status;
   if(tradeManager == NULL || !tradeManager.PositionClose(closeTicket))
     {
      LogOperationError("close_failed", "close", "", totalVolume, averageEntry);
      return false;
     }

   status = Status_Closed;
   SyncDeals();
   CalculatePNL();
   LogStatusChange(from, status, "closed");
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::ClosePartial(double _volume)
  {
   if(!IsFilled())
     {
      LogOperationError("close_failed", "close_partial", "", _volume);
      return false;
     }
   if(_volume <= 0.0)
     {
      LogOperationError("close_failed", "close_partial", "", _volume);
      return false;
     }
   if(_volume >= totalVolume)
      return Close();

   ulong closeTicket = (positionID != 0) ? positionID : ticketID;
   TradeStatus from = status;
   if(tradeManager == NULL || !tradeManager.PositionClosePartial(closeTicket, _volume))
     {
      LogOperationError("close_failed", "close_partial", "", _volume);
      return false;
     }

   SyncBroker();
   SyncDeals();
   CalculatePNL();
   if(status != from)
      LogStatusChange(from, status, status == Status_Closed ? "closed" : "status_changed");
   LogPartialClosed(_volume);
   return true;
  }
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::EntryExists(ulong dealTicket)
  {
   for(int i = 0; i < ArraySize(entries); i++)
      if(entries[i].ticket == dealTicket)
         return true;
   return false;
  }

bool Trade::ExitExists(ulong dealTicket)
  {
   for(int i = 0; i < ArraySize(exits); i++)
      if(exits[i].ticket == dealTicket)
         return true;
   return false;
  }

void Trade::ResolvePositionFromDeal(ulong dealTicket)
  {
   if(dealTicket == 0 || positionID != 0)
      return;
   HistorySelect(0, TimeCurrent());
   if(HistoryDealSelect(dealTicket))
     {
      long pid = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
      if(pid > 0)
         positionID = (ulong)pid;
     }
  }

void Trade::FindPositionFromOrderHistory()
  {
   if(positionID != 0 || ticketID == 0)
      return;
   HistorySelect(0, TimeCurrent());
   int total = HistoryDealsTotal();
   for(int i = total - 1; i >= 0; i--)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         continue;
      if((ulong)HistoryDealGetInteger(dealTicket, DEAL_ORDER) == ticketID)
        {
         long pid = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
         if(pid > 0)
           {
            positionID = (ulong)pid;
            return;
           }
        }
     }
  }

bool Trade::HasDealHistory()
  {
   if(ticketID == 0 && positionID == 0)
      return false;
   if(positionID != 0)
     {
      HistorySelectByPosition((long)positionID);
      if(HistoryDealsTotal() > 0)
         return true;
     }
   HistorySelect(0, TimeCurrent());
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         continue;
      if((ulong)HistoryDealGetInteger(dealTicket, DEAL_ORDER) == ticketID)
         return true;
     }
   return false;
  }

void Trade::SyncBroker()
  {
   if(ticketID == 0)
      return;

   bool orderExists = OrderSelect(ticketID);
   bool posExists = false;
   if(positionID != 0)
      posExists = PositionSelectByTicket(positionID);
   if(!posExists && ticketID != 0)
      posExists = PositionSelectByTicket(ticketID);

   if(posExists)
     {
      if(positionID == 0)
        {
         long pid = PositionGetInteger(POSITION_IDENTIFIER);
         if(pid > 0)
            positionID = (ulong)pid;
         else
            FindPositionFromOrderHistory();
         if(positionID == 0)
            positionID = ticketID;
        }
      ulong sel = (positionID != 0) ? positionID : ticketID;
      if(PositionSelectByTicket(sel))
        {
         status = Status_Filled;
         totalVolume = PositionGetDouble(POSITION_VOLUME);
         averageEntry = PositionGetDouble(POSITION_PRICE_OPEN);
         takeProfit = PositionGetDouble(POSITION_TP);
         stopLoss = PositionGetDouble(POSITION_SL);
        }
      return;
     }

   if(orderExists)
     {
      if(OrderSelect(ticketID))
        {
         status = Status_Pending;
         totalVolume = 0.0;
         averageEntry = OrderGetDouble(ORDER_PRICE_OPEN);
         takeProfit = OrderGetDouble(ORDER_TP);
         stopLoss = OrderGetDouble(ORDER_SL);
        }
      return;
     }

   // Neither an active order nor an open position exists.
   if(status == Status_Pending)
     {
      if(positionID != 0 || HasDealHistory())
         status = Status_Closed;
      else
         status = Status_Cancelled;
     }
   else if(status == Status_Filled)
     {
      status = Status_Closed;
     }
  }

void Trade::SyncDeals()
  {
   if(ticketID == 0 && positionID == 0)
      return;
   long pid = (positionID != 0) ? (long)positionID : (long)ticketID;
   HistorySelectByPosition(pid);
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         continue;
      long dealType = HistoryDealGetInteger(dealTicket, DEAL_TYPE);
      long dealEntry = HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
      if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
         continue;

      if(dealEntry == DEAL_ENTRY_IN)
        {
         if(!EntryExists(dealTicket))
           {
            Entry e(dealTicket);
            AddArray(entries, e);
            LogEntryAdded(e.volume, e.price, e.time);
           }
        }
      else if(dealEntry == DEAL_ENTRY_OUT || dealEntry == DEAL_ENTRY_OUT_BY)
        {
         if(!ExitExists(dealTicket))
           {
            Exit x(dealTicket);
            AddArray(exits, x);
            LogExitAdded(x.ticket, x.volume, x.price, x.NetProfit(), x.time);
           }
        }
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void              Trade::CalculatePNL()
  {
   double entryVolume = 0.0;
   double entryCost = 0.0;
   for(int i = 0; i < ArraySize(entries); i++)
     {
      entryVolume += entries[i].volume;
      entryCost += entries[i].NetCost();
     }

   double exitVolume = 0.0;
   double exitValue = 0.0;
   double exitNet = 0.0;
   for(int i = 0; i < ArraySize(exits); i++)
     {
      exitVolume += exits[i].volume;
      exitValue += exits[i].price * exits[i].volume;
      exitNet += exits[i].NetProfit();
     }
   averageExit = (exitVolume > 0.0) ? exitValue / exitVolume : 0.0;

   bool posSelected = false;
   if(positionID != 0)
      posSelected = PositionSelectByTicket(positionID);
   if(!posSelected && status == Status_Filled && ticketID != 0)
      posSelected = PositionSelectByTicket(ticketID);

   double openVolume = 0.0;
   double openProfit = 0.0;
   double openSwap = 0.0;
   if(posSelected)
     {
      openVolume = PositionGetDouble(POSITION_VOLUME);
      openProfit = PositionGetDouble(POSITION_PROFIT);
      openSwap = PositionGetDouble(POSITION_SWAP);
     }

   if(posSelected)
     {
      double closedRatio = 0.0;
      if(entryVolume > 0.0)
         closedRatio = (entryVolume - openVolume) / entryVolume;
      if(closedRatio < 0.0)
         closedRatio = 0.0;
      if(closedRatio > 1.0)
         closedRatio = 1.0;
      realizedPNL = exitNet + entryCost * closedRatio;
      unrealizedPNL = openProfit + openSwap + entryCost * (1.0 - closedRatio);
     }
   else
     {
      realizedPNL = exitNet + entryCost;
      unrealizedPNL = 0.0;
     }
   totalPNL = realizedPNL + unrealizedPNL;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetTakeProfitAbs(double absTakeProfit)
  {
   if(absTakeProfit == takeProfit)
      return true;
   double oldValue = takeProfit;
   bool ok = false;
   if(IsFilled())
     {
      if(tradeManager == NULL)
         ok = false;
      else
         ok = tradeManager.PositionModify((positionID != 0) ? positionID : ticketID, stopLoss, absTakeProfit);
     }
   else if(IsPending())
     {
      if(tradeManager == NULL)
         ok = false;
      else
         ok = tradeManager.OrderModify(ticketID, averageEntry, stopLoss, absTakeProfit, ORDER_TIME_GTC, 0);
     }
   else
     {
      LogOperationError("modify_failed", "modify_tp", "", 0.0, absTakeProfit);
      return false;
     }
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, absTakeProfit);
      return false;
     }
   takeProfit = absTakeProfit;
   LogEvent ev = Logger.Info("Trade", "tp_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", takeProfit, PriceDigits(), true);
   ev.Emit();
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetTakeProfitRel(double relTakeProfit)
  {
   double newTakeProfit = direction == DirectionLong ? averageEntry + relTakeProfit : averageEntry - relTakeProfit;
   return SetTakeProfitAbs(newTakeProfit);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetStopLossAbs(double absStopLoss)
  {
   if(absStopLoss == stopLoss)
      return true;
   double oldValue = stopLoss;
   bool ok = false;
   if(IsFilled())
     {
      if(tradeManager == NULL)
         ok = false;
      else
         ok = tradeManager.PositionModify((positionID != 0) ? positionID : ticketID, absStopLoss, takeProfit);
     }
   else if(IsPending())
     {
      if(tradeManager == NULL)
         ok = false;
      else
         ok = tradeManager.OrderModify(ticketID, averageEntry, absStopLoss, takeProfit, ORDER_TIME_GTC, 0);
     }
   else
     {
      LogOperationError("modify_failed", "modify_sl", "", 0.0, absStopLoss);
      return false;
     }
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, absStopLoss);
      return false;
     }
   stopLoss = absStopLoss;
   LogEvent ev = Logger.Info("Trade", "sl_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", stopLoss, PriceDigits(), true);
   ev.Emit();
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetStopLossRel(double relStopLoss)
  {
   double newStopLoss;
   direction == DirectionLong ? newStopLoss = averageEntry - relStopLoss : newStopLoss = averageEntry + relStopLoss;
   return SetStopLossAbs(newStopLoss);
  }


//+------------------------------------------------------------------+
//| Logging implementations                                          |
//+------------------------------------------------------------------+
int Trade::PriceDigits()
  {
   if(symbol != "")
     {
      int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
      if(digits > 0)
         return digits;
     }
   return _Digits;
  }

void Trade::LogStatusChange(TradeStatus from, TradeStatus to, string eventName, string orderType)
  {
   if(from == to)
      return;
   LogEvent ev = Logger.Info("Trade", eventName);
   ev.Int("ticket", (long)ticketID);
   ev.Str("symbol", symbol);
   ev.Str("side", TradeDirectionName(direction));
   ev.Str("from", TradeStatusName(from));
   ev.Str("to", TradeStatusName(to));
   ev.Str("order_type", orderType);
   ev.Num("volume", totalVolume, 2);
   ev.Price("price", averageEntry, PriceDigits());
   ev.Price("tp", takeProfit, PriceDigits());
   ev.Price("sl", stopLoss, PriceDigits());
   if(eventName == "closed")
     {
      double exitPrice = GetLastExitPrice();
      double realized = realizedPNL;
      double histPrice = 0.0;
      double histRealized = 0.0;
      if(GetClosedOutcome(histPrice, histRealized))
        {
         if(histPrice != 0.0)
            exitPrice = histPrice;
         realized = histRealized;
        }
      if(exitPrice == 0.0 && tradeManager != NULL)
         exitPrice = tradeManager.ResultPrice();
      ev.Price("exit_price", exitPrice, PriceDigits());
      ev.Num("realized_pnl", realized, 2);
      ev.Num("total_pnl", realized + unrealizedPNL, 2);
     }
   ev.Emit();
  }

bool Trade::GetClosedOutcome(double &exitPrice, double &realized)
  {
   exitPrice = 0.0;
   realized = 0.0;
   bool found = false;
   long pid = (positionID != 0) ? (long)positionID : (long)ticketID;
   HistorySelectByPosition(pid);
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         continue;
      long dealType = HistoryDealGetInteger(dealTicket, DEAL_TYPE);
      long dealEntry = HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
      if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
         continue;
      double dProfit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
      double dComm = HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
      double dSwap = HistoryDealGetDouble(dealTicket, DEAL_SWAP);
      if(dealEntry == DEAL_ENTRY_OUT || dealEntry == DEAL_ENTRY_OUT_BY)
        {
         exitPrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);
         realized += dProfit + dComm + dSwap;
         found = true;
        }
      else if(dealEntry == DEAL_ENTRY_IN)
        {
         realized += dComm + dSwap;
        }
     }
   return found;
  }

void Trade::LogOperationError(string eventName, string op, string orderType, double volume, double price)
  {
   LogEvent ev = Logger.Error("Trade", eventName);
   ev.Str("op", op);
   ev.Int("ticket", (long)ticketID);
   ev.Str("symbol", symbol);
   ev.Str("side", TradeDirectionName(direction));
   ev.Str("order_type", orderType);
   ev.Num("volume", volume, 2);
   ev.Price("price", price, PriceDigits());
   if(tradeManager != NULL)
     {
      ev.Int("retcode", (long)tradeManager.ResultRetcode());
      ev.Str("retcode_desc", tradeManager.ResultRetcodeDescription());
     }
   ev.Emit();
  }

void Trade::LogPartialClosed(double volume)
  {
   LogEvent ev = Logger.Info("Trade", "partial_closed");
   ev.Int("ticket", (long)ticketID);
   ev.Num("volume", volume, 2);
   ev.Price("exit_price", GetLastExitPrice(), PriceDigits());
   ev.Num("realized_pnl", realizedPNL, 2);
   ev.Num("remaining", totalVolume, 2);
   ev.Emit();
  }

void Trade::LogEntryAdded(double volume, double price, datetime time)
  {
   LogEvent ev = Logger.Info("Trade", "entry_added");
   ev.Int("ticket", (long)ticketID);
   ev.Num("volume", volume, 2);
   ev.Price("price", price, PriceDigits());
   ev.Str("time", LoggerTimestamp(time));
   ev.Emit();
  }

void Trade::LogExitAdded(ulong dealTicket, double volume, double price, double profit, datetime time)
  {
   LogEvent ev = Logger.Info("Trade", "exit_added");
   ev.Int("ticket", (long)ticketID);
   ev.Int("deal", (long)dealTicket);
   ev.Num("volume", volume, 2);
   ev.Price("price", price, PriceDigits());
   ev.Num("profit", profit, 2);
   ev.Str("time", LoggerTimestamp(time));
   ev.Emit();
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void Trade::Init(void)
  {
   tradeManager = NULL;
   lastStatus = Status_None;
   lastDealID = 0;
   symbol = "";
   direction = DirectionLong;
   status = Status_None;

   ticketID = 0;
   positionID = 0;
   totalVolume = 0.0;
   averageEntry = 0.0;
   averageExit = 0.0;
   takeProfit = 0.0;
   stopLoss = 0.0;
   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
   ArrayResize(entries, 0);
   ArrayResize(exits, 0);
  }

void Trade::ResetTracking()
  {
   lastDealID = 0;
   ticketID = 0;
   positionID = 0;
   totalVolume = 0.0;
   averageEntry = 0.0;
   averageExit = 0.0;
   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
   status = Status_None;
   lastStatus = Status_None;
   ArrayResize(entries, 0);
   ArrayResize(exits, 0);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double Trade::GetLastClosePNL(int offset = 0)
  {
   int count = ArraySize(exits);
   if(count <= 0)
      return 0.0;
   int index = count - 1 - offset;
   if(index < 0 || index >= count)
      return 0.0;
   return exits[index].NetProfit();
  }
//+------------------------------------------------------------------+

#endif
