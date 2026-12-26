//+------------------------------------------------------------------+
//|                                                        Trade.mqh |
//|                                                             Theo |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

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
      case Status_Open:      return "open";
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
class Trade
  {
private:
   CTrade            tradeManager;
   TradeStatus       lastStatus;

   void              Init();

   void              AddExit();
   void              AddEntry();
   void              UpdateStatus();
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
   bool              IsOpened() {return status == Status_Open;}
   bool              IsClosed() {return status == Status_Closed;}
   bool              IsNone()   {return status == Status_None;}

   bool              IsFilledOS() {return status == Status_Filled && lastStatus != status;}
   bool              IsCancelledOS() {return status == Status_Cancelled && lastStatus != status;}
   bool              IsOpenedOS() {return status == Status_Open && lastStatus != status;}
   bool              IsClosedOS() {return status == Status_Closed && lastStatus != status;}
   double            GetLastClosePNL(int offset);
   long              LastRetcode() { return (long)tradeManager.ResultRetcode(); }
   string            LastRetcodeDescription() { return tradeManager.ResultRetcodeDescription(); }


   bool              SetStopOrder(string _symbol, TradeDirection _direction, double _volume, double _entry, double _takeProfit=0.0, double _stopLoss = 0.0);
   void              SetTakeProfitAbs(double absTakeProfit);
   void              SetTakeProfitRel(double relTakeProfit);
   void              SetStopLossAbs(double absStopLoss);
   void              SetStopLossRel(double relStopLoss);
   bool              Close();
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
      status = Status_None;
      tradeManager = _tradeManager;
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
      UpdateStatus();

      // Update Entries
      if(IsFilledOS())
         AddEntry();

      // Update exits
      if(IsClosedOS())
         AddExit();

      CalculatePNL();

      if(status != from)
         LogStatusChange(from, status, status == Status_Closed ? "closed" : "status_changed");

      // set old status to trigger one shots
      lastStatus = status;
     }

   bool              Trade::Cancel()
     {
      if(!tradeManager.OrderDelete(ticketID))
        {
         LogOperationError("cancel_failed", "cancel");
         return false;
        }
      TradeStatus from = status;
      status = Status_Cancelled;
      LogStatusChange(from, status, "cancelled");
      return true;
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
         for(int i=0; i<ArraySize(entries); i++)
           {
            Arrow a = new Arrow(StringFormat("Entry %s", (string)ticketID), entries[i].time, entries[i].price, exits[0].time, exits[0].price);
            a.Create();
            AddArray(arrowArray, a);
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
               double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
               Arrow a = new Arrow(StringFormat("Entry %s", (string)ticketID), entries[i].time, entries[i].price, TimeCurrent(),currentPrice);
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
   if(IsLong())
     {
      if(tradeManager.BuyLimit(_volume, _entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC,0))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Open;
         LogStatusChange(from, status, "order_placed", "limit");
        }
      else
        {
         LogOperationError("order_failed", "buy_limit", "limit", _volume, _entry);
         return false;
        }
     }
   else
     {
      if(tradeManager.SellLimit(_volume, _entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Open;
         LogStatusChange(from, status, "order_placed", "limit");
        }
      else
        {
         LogOperationError("order_failed", "sell_limit", "limit", _volume, _entry);
         return false;
        }
     }
   return true;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::SetMarket(double _volume)
  {
   if(IsLong())
     {
      if(tradeManager.Buy(_volume, symbol, 0.0, stopLoss, takeProfit))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Filled;
         LogStatusChange(from, status, "market_filled", "market");
        }
      else
        {
         LogOperationError("order_failed", "buy", "market", _volume);
         return false;
        }
     }
   else
     {
      if(tradeManager.Sell(_volume, symbol, 0.0, stopLoss, takeProfit))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Filled;
         LogStatusChange(from, status, "market_filled", "market");
        }
      else
        {
         LogOperationError("order_failed", "sell", "market", _volume);
         return false;
        }
     }
   return true;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool              Trade::SetStopOrder(string _symbol, TradeDirection _direction, double _volume, double _entry, double _takeProfit=0.0, double _stopLoss = 0.0)
  {
   symbol = _symbol;
   direction = _direction;
   double entry = _entry;
   double volume = NormalizeDouble(_volume, 2);
   stopLoss = _stopLoss;
   takeProfit = _takeProfit;
   if(IsLong())
     {
      if(tradeManager.BuyStop(volume, entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC,0))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Open;
         LogStatusChange(from, status, "order_placed", "stop");
        }
      else
         if(SetMarket(volume))
            return true;
         else
            return false;
     }
   else
     {
      if(tradeManager.SellStop(volume, entry, symbol, stopLoss, takeProfit, ORDER_TIME_GTC, 0))
        {
         ticketID = tradeManager.ResultOrder();
         double tradeVolume =  tradeManager.RequestVolume();
         double tradeEntry = tradeManager.RequestPrice();
         averageEntry = (averageEntry * totalVolume + tradeVolume * tradeEntry) / (totalVolume + tradeVolume);
         totalVolume = totalVolume + tradeVolume;
         TradeStatus from = status;
         status = Status_Open;
         LogStatusChange(from, status, "order_placed", "stop");
        }
      else
         if(SetMarket(volume))
            return true;
         else
            return false;
     }
   return true;
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
bool Trade::Close()
  {
   if(tradeManager.PositionClose(ticketID))
     {
      TradeStatus from = status;
      status=Status_Closed;
      CalculatePNL();
      LogStatusChange(from, status, "closed");
     }
   else
     {
      LogOperationError("close_failed", "close", "", totalVolume, averageEntry);
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool Trade::ClosePartial(double _volume)
  {
   if(tradeManager.PositionClosePartial(ticketID, _volume))
     {
      AddExit();
      CalculatePNL();
      LogPartialClosed(_volume);
     }
   else
     {
      LogOperationError("close_failed", "close_partial", "", _volume);
      return false;
     }
   return true;
  }
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void              Trade::AddExit()
  {
// get deals
   HistorySelectByPosition(ticketID);
// get information on latest deal
   ulong ticket = HistoryDealGetTicket(HistoryDealsTotal()-1);
   long dealType = HistoryDealGetInteger(ticket, DEAL_TYPE);
   long dealEntry = HistoryDealGetInteger(ticket, DEAL_ENTRY);
   if((dealType == DEAL_TYPE_BUY || dealType == DEAL_TYPE_SELL) &&
      (dealEntry == DEAL_ENTRY_OUT))
     {
      Exit e(ticket);
      AddArray(exits, e);
      totalVolume -= e.volume;
      LogExitAdded(e.ticket, e.volume, e.price, e.profit, e.time);
      //break;
     }
   else
     {
      LogEvent ev = Logger.Error("Trade", "exit_not_found");
      ev.Int("ticket", (long)ticketID);
      ev.Int("deal", (long)ticket);
      ev.Str("reason", "exit not found");
      ev.Emit();
     }
//}
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void              Trade::AddEntry()
  {
// get deals
   HistorySelectByPosition(ticketID);
// get information on first deal
   ulong ticket = HistoryDealGetTicket(0);
   long dealType = HistoryDealGetInteger(ticket, DEAL_TYPE);
   long dealEntry = HistoryDealGetInteger(ticket, DEAL_ENTRY);
   if((dealType == DEAL_TYPE_BUY || dealType == DEAL_TYPE_SELL) &&
      (dealEntry == DEAL_ENTRY_IN))
     {
      double volume = HistoryDealGetDouble(ticket,DEAL_VOLUME);
      double entry = HistoryDealGetDouble(ticket,DEAL_PRICE);
      datetime time = (datetime) HistoryDealGetInteger(ticket, DEAL_TIME);
      Entry e(volume, entry, time);
      AddArray(entries, e);
      LogEntryAdded(volume, entry, time);
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void              Trade::UpdateStatus()
  {
// status cancelled and opened are set on entry/cancel
   if(PositionSelectByTicket(ticketID))
      status = Status_Filled;
   if(IsFilled() && ! PositionSelectByTicket(ticketID))
      status = Status_Closed;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void              Trade::CalculatePNL()
  {
// unrealized profit
   if(PositionSelectByTicket(ticketID))
      unrealizedPNL = PositionGetDouble(POSITION_PROFIT);
   else
      unrealizedPNL = 0.0;

// realized profit
   realizedPNL = 0.0;
   for(int i=0;i<ArraySize(exits);i++)
     {
      realizedPNL = realizedPNL + exits[i].profit;
     }
   totalPNL = unrealizedPNL + realizedPNL;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void Trade::SetTakeProfitAbs(double absTakeProfit)
  {
   if(absTakeProfit == takeProfit)
      return;
   double oldValue = takeProfit;
   takeProfit = absTakeProfit;
   bool ok = false;
   if(IsFilled())
      ok = tradeManager.PositionModify(ticketID, stopLoss, takeProfit);
   else
      ok = tradeManager.OrderModify(ticketID, averageEntry, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, takeProfit);
      return;
     }
   LogEvent ev = Logger.Info("Trade", "tp_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", takeProfit, PriceDigits(), true);
   ev.Emit();
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void Trade::SetTakeProfitRel(double relTakeProfit)
  {
   double newTakeProfit = direction == DirectionLong ? averageEntry + relTakeProfit : averageEntry - relTakeProfit;
   if(newTakeProfit == takeProfit)
      return;
   double oldValue = takeProfit;
   takeProfit = newTakeProfit;
   bool ok = false;
   if(IsFilled())
      ok = tradeManager.PositionModify(ticketID, stopLoss, takeProfit);
   else
      ok = tradeManager.OrderModify(ticketID, averageEntry, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, takeProfit);
      return;
     }
   LogEvent ev = Logger.Info("Trade", "tp_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", takeProfit, PriceDigits(), true);
   ev.Emit();
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void Trade::SetStopLossAbs(double absStopLoss)
  {
   if(absStopLoss == stopLoss)
      return;
   double oldValue = stopLoss;
   stopLoss = absStopLoss;
   bool ok = false;
   if(IsFilled())
      ok = tradeManager.PositionModify(ticketID, stopLoss, takeProfit);
   else
      ok = tradeManager.OrderModify(ticketID, averageEntry, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, stopLoss);
      return;
     }
   LogEvent ev = Logger.Info("Trade", "sl_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", stopLoss, PriceDigits(), true);
   ev.Emit();
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void Trade::SetStopLossRel(double relStopLoss)
  {
   double newStopLoss;
   direction == DirectionLong ? newStopLoss = averageEntry - relStopLoss : newStopLoss = averageEntry + relStopLoss;
   if(newStopLoss == stopLoss)
      return;
   double oldValue = stopLoss;
   stopLoss = newStopLoss;
   bool ok = false;
   if(IsFilled())
      ok = tradeManager.PositionModify(ticketID, stopLoss, takeProfit);
   else
      ok = tradeManager.OrderModify(ticketID, averageEntry, stopLoss, takeProfit, ORDER_TIME_GTC, 0);
   if(!ok)
     {
      LogOperationError("modify_failed", IsFilled() ? "modify_position" : "modify_order", "", 0.0, stopLoss);
      return;
     }
   LogEvent ev = Logger.Info("Trade", "sl_changed");
   ev.Int("ticket", (long)ticketID);
   ev.Price("old", oldValue, PriceDigits(), true);
   ev.Price("new", stopLoss, PriceDigits(), true);
   ev.Emit();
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
      if(exitPrice == 0.0)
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
   HistorySelectByPosition(ticketID);
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         continue;
      long dealType = HistoryDealGetInteger(dealTicket, DEAL_TYPE);
      long dealEntry = HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
      if((dealType == DEAL_TYPE_BUY || dealType == DEAL_TYPE_SELL) && dealEntry == DEAL_ENTRY_OUT)
        {
         exitPrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);
         realized += HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
         found = true;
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
   ev.Int("retcode", (long)tradeManager.ResultRetcode());
   ev.Str("retcode_desc", tradeManager.ResultRetcodeDescription());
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
   lastStatus = Status_None;
   symbol = "";
   direction = DirectionLong;
   status = Status_None;

   ticketID = 0;
   totalVolume = 0.0;
   averageEntry = 0.0;
   takeProfit = 0.0;
   stopLoss = 0.0;
   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double Trade::GetLastClosePNL(int offset = 0)
  {
   if(ArraySize(exits) <= 0)
      return 0.0;
   double _profit = exits[ArraySize(exits) - offset - 1].profit;
   return _profit;
  }
//+------------------------------------------------------------------+
