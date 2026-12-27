//+------------------------------------------------------------------+
//|                                                   HedgeTrade.mqh |
//|                                  Copyright 2024, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link "https://www.mql5.com"
#property version "1.00"

#include <MQL5_Library\Trade\Trade.mqh>
#include <MQL5_Library\HedgeTrade\HedgeClasses.mqh>

//+------------------------------------------------------------------+
//| Logging helpers                                                  |
//+------------------------------------------------------------------+
int HedgeSymbolDigits(string sym)
  {
   if(sym != "")
     {
      int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      if(digits > 0)
         return digits;
     }
   return _Digits;
  }

string HedgeStatusName(HedgeStatus value)
  {
   switch(value)
     {
      case HedgeStatus_Open:     return "open";
      case HedgeStatus_Filled:   return "filled";
      case HedgeStatus_Balanced: return "balanced";
      case HedgeStatus_Hedged:   return "hedged";
      case HedgeStatus_Trimming: return "trimming";
      case HedgeStatus_Trimmed:  return "trimmed";
      case HedgeStatus_Closed:   return "closed";
      case HedgeStatus_Closing:  return "closing";
      case HedgeStatus_Cancelled:return "cancelled";
     }
   return "none";
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class HedgeTrade
  {
private:
   CTrade            tradeManager;
   HedgeStatus       lastStatus;
   bool              _onStateEntry;
   bool              OnStateEntry() {  bool retVal = _onStateEntry; _onStateEntry = false; return retVal;}

   double            _collectedProfit;
   void              Init();
   void              OpenHedge();;
   void              TransitionToState(HedgeStatus newStatus);
   void              UpdateStatus();
   void              UpdateStatus2();
   void              CalculatePnl();

   void              LogStatusChange(HedgeStatus from, HedgeStatus to);
   void              LogHedgeError(string eventName, string op);
   void              LogHedgeOrderPlaced(Trade &trade, double volume, double entry, double tp);
   void              LogTrimResult(bool ok, double volume);
   void              LogDistanceChange(string eventName, double oldValue, double newValue);

public:
   string            symbol;
   TradeDirection    initialDirection;
   HedgeStatus       status;

   double            initialHedgeDistance;
   double            initialProfitDistance;
   double            initialEntry;
   double            initialHedgeEntry;
   double            hedgeDistance;
   double            profitDistance;

   bool              IsPending() { return status == HedgeStatus_Open; }
   bool              IsFilled() { return status == HedgeStatus_Filled; }
   bool              IsHedged() { return status == HedgeStatus_Hedged; }
   bool              IsClosed() { return status == HedgeStatus_Closed; }

   bool              IsPendingOS() { return status == HedgeStatus_Open && lastStatus != status; }
   bool              IsFilledOS() { return status == HedgeStatus_Filled && lastStatus != status; }
   bool              IsHedgedOS() { return status == HedgeStatus_Hedged && lastStatus != status; }
   bool              IsClosedOS() { return status == HedgeStatus_Closed && lastStatus != status; }

   void              SetHedgeDistance(double distance);
   void              ResetHedgeDistance();

   void              SetProfitDistance(double distance);
   void              ResetProfitDistance();

   Trade             initialTrade;
   Trade             hedgeTrade;

   double            realizedPNL;
   double            unrealizedPNL;
   double            totalPNL;

   double            Volume() {return initialTrade.totalVolume;}

   double            CollectedProfit() { return _collectedProfit; }

                     HedgeTrade() {}
                     HedgeTrade(CTrade &_tradeManager)
     {
      status = HedgeStatus_None;
      tradeManager = _tradeManager;
      initialTrade = new Trade(tradeManager);
      hedgeTrade = new Trade(tradeManager);
     }

   bool              Open(string _symbol, TradeDirection direction, double volume, double entry, double _profitDistance, double _hedgeDistance);

   void              Update();

   bool              TrimUsingProfit();

   void              BalanceHedge();

   bool              Close();

  };


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::TrimUsingProfit()
  {
   if(initialTrade.IsFilled() == false && hedgeTrade.IsFilled() == false)
     {
      // cannot be trimmed, no position open
      return false;
     }
   if(initialTrade.IsFilled())
     {
      double profitPerLot = MathAbs(initialTrade.unrealizedPNL / initialTrade.totalVolume);
      double lots = MathFloor(_collectedProfit / profitPerLot * 100) / 100;         // * 100 / 100 to floor on 0.01 lots
      lots = lots > initialTrade.totalVolume ? initialTrade.totalVolume : lots;
      if(lots >= 0.01)
        {
         bool ok = initialTrade.ClosePartial(lots);
         LogTrimResult(ok, lots);
         return true;
        }
     }
   if(hedgeTrade.IsFilled())
     {
      double profitPerLot = MathAbs(hedgeTrade.unrealizedPNL / hedgeTrade.totalVolume);
      double lots = MathFloor(_collectedProfit / profitPerLot * 100) / 100;         // * 100 / 100 to floor on 0.01 lots;
      if(lots >= 0.01)
        {
         bool ok = initialTrade.ClosePartial(lots);
         LogTrimResult(ok, lots);
         return true;
        }
     }
   return false;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::BalanceHedge()
  {
   if(!initialTrade.IsOpened() && !initialTrade.IsFilled())
     {
      double _lastExit = initialTrade.GetLastExitPrice();
      double _entry = initialDirection == DirectionLong ? _lastExit + hedgeDistance : _lastExit - hedgeDistance;
      // Overwrite if trade is initial trade
      if(_lastExit == 0)
         _entry = initialEntry;

      double _volume = hedgeTrade.totalVolume;
      double _tp = initialDirection == DirectionLong ? _entry + profitDistance : _entry - profitDistance;

      initialTrade = new Trade(tradeManager);
      //if(!initialTrade.Enter(symbol, initialDirection, _volume, _entry, _tp, 0.0))
      if(!initialTrade.SetStopOrder(symbol, initialDirection, _volume, _entry, _tp))
         LogHedgeError("initial_order_failed", "balance_initial");
      return;
     }

   if(!hedgeTrade.IsOpened() && !hedgeTrade.IsFilled())
     {
      TradeDirection _direction = Trade::OppositeDirection(initialDirection);
      double _lastExit = hedgeTrade.GetLastExitPrice();
      double _entry = _direction == DirectionLong ? _lastExit + hedgeDistance : _lastExit - hedgeDistance;

      // Overwrite if trade is initial trade
      if(_lastExit == 0.0)
         _entry = initialHedgeEntry;

      double _volume = initialTrade.totalVolume;
      double _tp = _direction == DirectionLong ? _entry + profitDistance : _entry - profitDistance;
      hedgeTrade = new Trade(tradeManager);
      if(!hedgeTrade.SetStopOrder(symbol, _direction, _volume, _entry, _tp))
         LogHedgeError("hedge_setup_failed", "balance_hedge");
      else
         LogHedgeOrderPlaced(hedgeTrade, _volume, _entry, _tp);
      return;
     }
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::Update()
  {
   UpdateStatus2();
   CalculatePnl();

// open / close hedge
// BalanceHedge();

// Trim the opposing side
   if(IsHedged() && false)
     {
      if((initialTrade.IsClosedOS() && hedgeTrade.IsClosed() == false) || (hedgeTrade.IsClosedOS() && initialTrade.IsClosed() == false))
         TrimUsingProfit();
     }
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::UpdateStatus()
  {
// update trades
   initialTrade.Update();
   hedgeTrade.Update();

   lastStatus = status;
   HedgeStatus from = status;

// update status
   if(initialTrade.IsClosed() && hedgeTrade.IsOpened() == false && hedgeTrade.IsFilled() == false)
      status = HedgeStatus_Closed;

   else
      if(initialTrade.IsFilled() && hedgeTrade.IsFilled())
         status = HedgeStatus_Hedged;
      else
         if((initialTrade.IsFilled() && hedgeTrade.IsOpened()) || (initialTrade.IsOpened() && hedgeTrade.IsFilled()))
            status = HedgeStatus_Filled;
         else
            if((initialTrade.IsOpened() || initialTrade.IsCancelled()) && hedgeTrade.IsOpened())
               status = HedgeStatus_Open;
   if(status != from)
      LogStatusChange(from, status);
  }


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::TransitionToState(HedgeStatus newStatus)
  {
   HedgeStatus from = status;
   _onStateEntry = true;
   lastStatus = status;
   status = newStatus;
   LogStatusChange(from, newStatus);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::UpdateStatus2()
  {
   initialTrade.Update();
   hedgeTrade.Update();

   switch(status)
     {
      case HedgeStatus_None:
         if(initialTrade.IsOpened())
            TransitionToState(HedgeStatus_Open);
         if(initialTrade.IsFilled())
            TransitionToState(HedgeStatus_Filled);
         break;

      case HedgeStatus_Open:
         if(initialTrade.IsFilled())
            TransitionToState(HedgeStatus_Filled);
         if(initialTrade.IsCancelled())
            TransitionToState(HedgeStatus_Cancelled);
         break;

      case HedgeStatus_Filled:
         if(OnStateEntry())
            BalanceHedge();

         // balanced
         if((initialTrade.IsFilled() || initialTrade.IsOpened()) && (hedgeTrade.IsFilled() || hedgeTrade.IsOpened()))
            TransitionToState(HedgeStatus_Balanced);

         // both closed or cancelled
         if((initialTrade.IsClosed() && hedgeTrade.IsCancelled()) || (initialTrade.IsCancelled() && hedgeTrade.IsClosed()))
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Balanced:
         // Both filled
         if(initialTrade.IsFilled() && hedgeTrade.IsFilled())
            TransitionToState(HedgeStatus_Hedged);
         if((initialTrade.IsClosed() && hedgeTrade.IsOpened()) || (hedgeTrade.IsClosed() && initialTrade.IsOpened()))
            TransitionToState(HedgeStatus_Closing);
         break;

      case HedgeStatus_Hedged:
         if(initialTrade.IsClosed() || hedgeTrade.IsClosed())
            TransitionToState(HedgeStatus_Trimming);
         break;

      case HedgeStatus_Trimming:
         if(initialTrade.IsClosed())
            _collectedProfit += initialTrade.realizedPNL;
         else
            _collectedProfit += hedgeTrade.realizedPNL;
         if(TrimUsingProfit())
            TransitionToState(HedgeStatus_Trimmed);
         else
            TransitionToState(HedgeStatus_Filled);
         break;

      case HedgeStatus_Trimmed:
         if(initialTrade.IsFilled())
           {
            _collectedProfit += initialTrade.GetLastClosePNL();
           }
         if(hedgeTrade.IsFilled())
           {
            _collectedProfit += hedgeTrade.GetLastClosePNL();
           }
         TransitionToState(HedgeStatus_Filled);
         break;

      case HedgeStatus_Closing:
         // Close if not yet closed (due to external close)
         if(hedgeTrade.IsFilled())
            hedgeTrade.Close();
         if(initialTrade.IsFilled())
            initialTrade.Close();

         // Cancel opposing trade if still open
         if(!hedgeTrade.IsClosed() && !hedgeTrade.IsCancelled() && !hedgeTrade.IsNone())
            hedgeTrade.Cancel();
         if(!initialTrade.IsClosed() && !initialTrade.IsCancelled() && !initialTrade.IsNone())
            initialTrade.Cancel();

         if((initialTrade.IsClosed() || initialTrade.IsCancelled())
            && (hedgeTrade.IsClosed() || hedgeTrade.IsCancelled()))
           {
            TransitionToState(HedgeStatus_Closed);
           }

         break;

      case HedgeStatus_Closed:
         // do nothing
         break;
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::CalculatePnl()
  {
// calculate pnl
   unrealizedPNL = initialTrade.unrealizedPNL + hedgeTrade.unrealizedPNL;
   realizedPNL = initialTrade.realizedPNL + hedgeTrade.realizedPNL;
   totalPNL = initialTrade.totalPNL + hedgeTrade.totalPNL;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::Open(string _symbol, TradeDirection direction, double volume, double entry, double _profitDistance, double _hedgeDistance)
  {
   symbol = _symbol;
   initialHedgeDistance = _hedgeDistance;
   initialProfitDistance = _profitDistance;
   initialEntry = entry;
   hedgeDistance = initialHedgeDistance;
   profitDistance = initialProfitDistance;
   initialDirection = direction;
   if(direction == DirectionLong)
      initialHedgeEntry = initialEntry - initialHedgeDistance;
   else
      initialHedgeEntry = initialEntry + initialHedgeDistance;

// enter long or short depending on direction
   double tp = direction == DirectionLong ? entry + profitDistance : entry - profitDistance;
   bool ok = initialTrade.Enter(symbol, direction, volume, entry, tp, 0.0);
   if(ok)
     {
      LogEvent ev = Logger.Info("HedgeTrade", "opened");
      ev.Str("symbol", symbol);
      ev.Str("direction", TradeDirectionName(direction));
      ev.Num("volume", volume, 2);
      ev.Price("entry", entry, HedgeSymbolDigits(symbol));
      ev.Num("profit_distance", profitDistance, HedgeSymbolDigits(symbol));
      ev.Num("hedge_distance", hedgeDistance, HedgeSymbolDigits(symbol));
      ev.Int("initial_ticket", (long)initialTrade.ticketID);
      ev.Emit();
     }
   else
      LogHedgeError("open_failed", "open");
   return ok;
  }


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::Close()
  {
   TransitionToState(HedgeStatus_Closing);
   LogEvent ev = Logger.Info("HedgeTrade", "close_requested");
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Emit();
   return true;
  }

//+------------------------------------------------------------------+
void HedgeTrade::LogStatusChange(HedgeStatus from, HedgeStatus to)
  {
   if(from == to)
      return;
   bool closing = (to == HedgeStatus_Closed);
   LogEvent ev = Logger.Info("HedgeTrade", closing ? "closed" : "status_changed");
   if(closing)
      ev.Rollup(true);
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Str("from", HedgeStatusName(from));
   ev.Str("to", HedgeStatusName(to));
   if(closing)
     {
      ev.Num("realized_pnl", initialTrade.realizedPNL + hedgeTrade.realizedPNL, 2);
      ev.Num("total_pnl", initialTrade.totalPNL + hedgeTrade.totalPNL, 2);
      ev.Num("collected_profit", _collectedProfit, 2);
     }
   ev.Emit();
  }

void HedgeTrade::LogHedgeError(string eventName, string op)
  {
   LogEvent ev = Logger.Error("HedgeTrade", eventName);
   ev.Str("op", op);
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Str("symbol", symbol);
   ev.Str("direction", TradeDirectionName(initialDirection));
   ev.Int("retcode", (long)tradeManager.ResultRetcode());
   ev.Str("retcode_desc", tradeManager.ResultRetcodeDescription());
   ev.Emit();
  }

void HedgeTrade::LogHedgeOrderPlaced(Trade &trade, double volume, double entry, double tp)
  {
   LogEvent ev = Logger.Info("HedgeTrade", "hedge_order_placed");
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)trade.ticketID);
   ev.Str("direction", TradeDirectionName(trade.direction));
   ev.Num("volume", volume, 2);
   ev.Price("entry", entry, HedgeSymbolDigits(symbol));
   ev.Price("tp", tp, HedgeSymbolDigits(symbol));
   ev.Emit();
  }

void HedgeTrade::LogTrimResult(bool ok, double volume)
  {
   if(ok)
     {
      LogEvent ev = Logger.Info("HedgeTrade", "trimmed");
      ev.Int("initial_ticket", (long)initialTrade.ticketID);
      ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
      ev.Num("volume", volume, 2);
      ev.Num("collected_profit", _collectedProfit, 2);
      ev.Emit();
     }
   else
      LogHedgeError("trim_failed", "trim");
  }

void HedgeTrade::LogDistanceChange(string eventName, double oldValue, double newValue)
  {
   // Uninitialised HedgeTrade instances can hold garbage in distance fields; never log it.
   if(!MathIsValidNumber(oldValue) || MathAbs(oldValue) > 1000000000.0)
      oldValue = 0.0;
   if(!MathIsValidNumber(newValue) || MathAbs(newValue) > 1000000000.0)
      newValue = 0.0;
   if(oldValue == newValue)
      return;
   LogEvent ev = Logger.Info("HedgeTrade", eventName);
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Num("old", oldValue, HedgeSymbolDigits(symbol), true);
   ev.Num("new", newValue, HedgeSymbolDigits(symbol), true);
   ev.Emit();
  }

//+------------------------------------------------------------------+
void HedgeTrade::Init()
  {
   status = HedgeStatus_None;
   lastStatus = HedgeStatus_None;
   symbol = "";
   initialDirection = DirectionLong;
   initialTrade = new Trade(tradeManager);
   hedgeTrade = new Trade(tradeManager);

   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
  }
//+------------------------------------------------------------------+
void HedgeTrade::OpenHedge()
  {
   if(hedgeTrade.IsFilled() == false && hedgeTrade.IsOpened() == false)
     {
      TradeDirection direction;
      double entry;
      if(initialDirection == DirectionLong)
        {
         direction = DirectionShort;
         entry = initialTrade.averageEntry - hedgeDistance;
        }
      else
        {
         direction = DirectionLong;
         entry = initialTrade.averageEntry + hedgeDistance;
        }
      double volume = initialTrade.totalVolume;
      double tp = direction == DirectionLong ? entry + profitDistance : entry - profitDistance;
      if(hedgeTrade.SetStopOrder(symbol, direction, volume, entry, tp))
         LogHedgeOrderPlaced(hedgeTrade, volume, entry, tp);
      else
         LogHedgeError("hedge_setup_failed", "open_hedge");
     }
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::SetHedgeDistance(double distance)
  {
   if(hedgeTrade.IsFilled())
      return;
   double oldValue = hedgeDistance;
   hedgeDistance = distance;
   LogDistanceChange("hedge_distance_changed", oldValue, hedgeDistance);

// open hedge if hedge is not yet opened
   if(hedgeTrade.IsOpened() == false)
     {
      OpenHedge();
     }
   else
      if(hedgeTrade.IsOpened() == true)
        {
         hedgeTrade.Cancel();
         OpenHedge();
        }
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::ResetHedgeDistance()
  {
   if(hedgeTrade.IsFilled())
      return;
   double oldValue = hedgeDistance;
   hedgeDistance = initialHedgeDistance;
   LogDistanceChange("hedge_distance_changed", oldValue, hedgeDistance);

// open hedge if hedge is not yet opened
   if(hedgeTrade.IsOpened() == false)
      OpenHedge();
   else
      if(hedgeTrade.IsOpened() == true)
        {
         hedgeTrade.Cancel();
         OpenHedge();
        }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::SetProfitDistance(double distance)
  {
   double oldValue = profitDistance;
   profitDistance = distance;
   LogDistanceChange("profit_distance_changed", oldValue, profitDistance);
   if(initialTrade.IsFilled() == true || initialTrade.IsOpened() == true)
     {
      initialTrade.SetTakeProfitRel(profitDistance);
     }
   if(hedgeTrade.IsFilled() == true || hedgeTrade.IsOpened() == true)
     {
      hedgeTrade.SetTakeProfitRel(profitDistance);
     }
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::ResetProfitDistance()
  {
   double oldValue = profitDistance;
   profitDistance = initialProfitDistance;
   LogDistanceChange("profit_distance_changed", oldValue, profitDistance);
   if(initialTrade.IsFilled() == true || initialTrade.IsOpened() == true)
     {
      initialTrade.SetTakeProfitRel(profitDistance);
     }
   if(hedgeTrade.IsFilled() == true || hedgeTrade.IsOpened() == true)
     {
      hedgeTrade.SetTakeProfitRel(profitDistance);
     }
  }
//+------------------------------------------------------------------+
