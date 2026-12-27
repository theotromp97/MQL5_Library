//+------------------------------------------------------------------+
//|                                                   HedgeTrade.mqh |
//|                                  Copyright 2024, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link "https://www.mql5.com"
#property version "1.00"

#ifndef MQL5_LIBRARY_HEDGE_TRADE_MQH
#define MQL5_LIBRARY_HEDGE_TRADE_MQH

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
      case HedgeStatus_Pending:  return "pending";
      case HedgeStatus_Filled:   return "filled";
      case HedgeStatus_Balanced: return "balanced";
      case HedgeStatus_Hedged:   return "hedged";
      case HedgeStatus_Trimming: return "trimming";
      case HedgeStatus_Trimmed:  return "trimmed";
      case HedgeStatus_Closing:  return "closing";
      case HedgeStatus_Closed:   return "closed";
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
   CTrade           *tradeManager;
   HedgeStatus       lastStatus;
   double            _retiredRealized;

   void              Init();
   void              UpdateState();
   void              TransitionToState(HedgeStatus newStatus);
   void              CalculatePnl();
   bool              PlaceHedge(double distance);
   bool              RebalanceLeg(Trade &leg, bool legIsInitial);
   bool              TrimClosedLeg(Trade &closedLeg, Trade &openLeg);

   void              LogStatusChange(HedgeStatus from, HedgeStatus to);
   void              LogHedgeError(string eventName, string op, Trade &failedTrade);
   void              LogHedgeOrderPlaced(Trade &trade, double volume, double entry, double tp);
   void              LogTrimResult(bool ok, double volume, Trade &openLeg);
   void              LogDistanceChange(string eventName, double oldValue, double newValue);
   void              LogCleanTradeClosed();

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

   bool              IsPending() { return status == HedgeStatus_Pending; }
   bool              IsOpened() { return IsPending(); }
   bool              IsFilled() { return status == HedgeStatus_Filled; }
   bool              IsHedged() { return status == HedgeStatus_Hedged; }
   bool              IsClosed() { return status == HedgeStatus_Closed; }

   bool              IsPendingOS() { return status == HedgeStatus_Pending && lastStatus != status; }
   bool              IsOpenedOS() { return IsPendingOS(); }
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

   double            CollectedProfit() { return realizedPNL; }

                     HedgeTrade()
     {
      tradeManager = NULL;
      Init();
     }
                     HedgeTrade(CTrade &_tradeManager)
     {
      tradeManager = GetPointer(_tradeManager);
      Init();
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
   if(initialTrade.IsClosed() && hedgeTrade.IsFilled())
      return TrimClosedLeg(initialTrade, hedgeTrade);
   if(hedgeTrade.IsClosed() && initialTrade.IsFilled())
      return TrimClosedLeg(hedgeTrade, initialTrade);
   return false;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::TrimClosedLeg(Trade &closedLeg, Trade &openLeg)
  {
   if(!openLeg.IsFilled() || openLeg.totalVolume <= 0.0)
      return false;

   double profit = closedLeg.realizedPNL;
   if(profit <= 0.0)
     {
      LogTrimResult(false, 0.0, openLeg);
      return false;
     }

   double lossPerLot = MathAbs(openLeg.unrealizedPNL) / openLeg.totalVolume;
   if(lossPerLot <= 0.0)
     {
      LogTrimResult(false, 0.0, openLeg);
      return false;
     }

   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = 0.01;
   double minLot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   if(minLot <= 0.0)
      minLot = step;

   double lots = profit / lossPerLot;
   lots = MathFloor(lots / step) * step;
   if(lots >= openLeg.totalVolume)
      lots = openLeg.totalVolume;
   else
      lots = MathFloor(lots / step) * step;

   if(lots < minLot && lots < openLeg.totalVolume)
     {
      LogTrimResult(false, lots, openLeg);
      return false;
     }

   lots = NormalizeDouble(lots, 8);
   bool ok = false;
   if(lots >= openLeg.totalVolume - step * 0.0001)
      ok = openLeg.Close();
   else
      ok = openLeg.ClosePartial(lots);
   LogTrimResult(ok, lots, openLeg);
   return ok;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::RebalanceLeg(Trade &leg, bool legIsInitial)
  {
   if(!leg.IsClosed() && !leg.IsCancelled())
      return false;

   TradeDirection dir = legIsInitial ? initialDirection : Trade::OppositeDirection(initialDirection);
   double lastExit = leg.GetLastExitPrice();
   double newEntry = 0.0;
   if(lastExit != 0.0)
      newEntry = (dir == DirectionLong) ? lastExit + initialHedgeDistance : lastExit - initialHedgeDistance;
   else
      newEntry = legIsInitial ? initialEntry : initialHedgeEntry;
   double tp = (dir == DirectionLong) ? newEntry + profitDistance : newEntry - profitDistance;

   double volume = legIsInitial ? hedgeTrade.totalVolume : initialTrade.totalVolume;
   if(volume <= 0.0)
      volume = legIsInitial ? initialTrade.totalVolume : hedgeTrade.totalVolume;

   Trade replacement = new Trade();
   replacement.SetTradeManager(tradeManager);
   bool ok = replacement.SetStopOrder(symbol, dir, volume, newEntry, tp, 0.0);
   if(!ok)
     {
      LogHedgeError("balance_failed", legIsInitial ? "balance_initial" : "balance_hedge", replacement);
      return false;
     }

   _retiredRealized += leg.realizedPNL;
   leg = replacement;
   LogHedgeOrderPlaced(leg, volume, newEntry, tp);
   return true;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool HedgeTrade::PlaceHedge(double distance)
  {
   if(!initialTrade.IsFilled())
      return false;
   if(hedgeTrade.IsFilled() || hedgeTrade.IsPending())
      return true;

   TradeDirection dir = Trade::OppositeDirection(initialDirection);
   double entry = (initialDirection == DirectionLong)
                  ? initialTrade.averageEntry - distance
                  : initialTrade.averageEntry + distance;
   double tp = (dir == DirectionLong) ? entry + profitDistance : entry - profitDistance;
   double volume = initialTrade.totalVolume;

   // pending hedge is being replaced; reset its accumulated state before placing the new one
   bool ok = hedgeTrade.SetStopOrder(symbol, dir, volume, entry, tp, 0.0);
   if(ok)
      LogHedgeOrderPlaced(hedgeTrade, volume, entry, tp);
   else
      LogHedgeError("hedge_setup_failed", "place_hedge", hedgeTrade);
   return ok;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::BalanceHedge()
  {
   if(initialTrade.IsPending())
      return;
   if(!initialTrade.IsFilled() && !initialTrade.IsClosed() && !initialTrade.IsCancelled())
      return;

   if(initialTrade.IsFilled() && !hedgeTrade.IsPending() && !hedgeTrade.IsFilled())
     {
      PlaceHedge(hedgeDistance);
     }
   else if(hedgeTrade.IsFilled() && !initialTrade.IsPending() && !initialTrade.IsFilled())
     {
      RebalanceLeg(initialTrade, true);
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::Update()
  {
   HedgeStatus from = status;
   initialTrade.Update();
   hedgeTrade.Update();
   CalculatePnl();
   UpdateState();
   CalculatePnl();
   lastStatus = from;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::UpdateState()
  {
   switch(status)
     {
      case HedgeStatus_None:
         if(initialTrade.IsPending())
            TransitionToState(HedgeStatus_Pending);
         else if(initialTrade.IsFilled())
            TransitionToState(HedgeStatus_Filled);
         else if(initialTrade.IsClosed())
            TransitionToState(HedgeStatus_Closed);
         else if(initialTrade.IsCancelled())
            TransitionToState(HedgeStatus_Cancelled);
         break;

      case HedgeStatus_Pending:
         if(initialTrade.IsFilled())
            TransitionToState(HedgeStatus_Filled);
         else if(initialTrade.IsCancelled())
            TransitionToState(HedgeStatus_Cancelled);
         else if(initialTrade.IsClosed())
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Filled:
         // Initial Trade just filled (or previous hedge placement failed): place Hedge Leg
         if(initialTrade.IsFilled())
           {
            if(hedgeTrade.IsPending() || hedgeTrade.IsFilled())
               TransitionToState(HedgeStatus_Balanced);
            else if(PlaceHedge(hedgeDistance))
               TransitionToState(HedgeStatus_Balanced);
           }
         else if(initialTrade.IsClosed() || initialTrade.IsCancelled())
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Balanced:
         if(initialTrade.IsFilled() && hedgeTrade.IsFilled())
            TransitionToState(HedgeStatus_Hedged);
         else if(initialTrade.IsClosed() && hedgeTrade.IsFilled())
            TransitionToState(HedgeStatus_Trimming);
         else if(hedgeTrade.IsClosed() && initialTrade.IsFilled())
            TransitionToState(HedgeStatus_Trimming);
         else if(initialTrade.IsClosed() && (hedgeTrade.IsPending() || hedgeTrade.IsCancelled() || hedgeTrade.IsNone()))
           {
            if(hedgeTrade.IsPending())
               hedgeTrade.Cancel();
            if(!hedgeTrade.IsPending())
              {
               LogCleanTradeClosed();
               TransitionToState(HedgeStatus_Closed);
              }
           }
         else if(hedgeTrade.IsClosed() && (initialTrade.IsPending() || initialTrade.IsCancelled() || initialTrade.IsNone()))
           {
            if(initialTrade.IsPending())
               initialTrade.Cancel();
            if(!initialTrade.IsPending())
              {
               LogCleanTradeClosed();
               TransitionToState(HedgeStatus_Closed);
              }
           }
         else if((initialTrade.IsClosed() || initialTrade.IsCancelled()) &&
                 (hedgeTrade.IsClosed() || hedgeTrade.IsCancelled()))
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Hedged:
         if(initialTrade.IsClosed() || hedgeTrade.IsClosed())
            TransitionToState(HedgeStatus_Trimming);
         else if((initialTrade.IsCancelled() || hedgeTrade.IsCancelled()) &&
                 (initialTrade.IsClosed() || hedgeTrade.IsClosed() || initialTrade.IsCancelled() || hedgeTrade.IsCancelled()))
           {
            if(!initialTrade.IsPending() && !hedgeTrade.IsPending() && !initialTrade.IsFilled() && !hedgeTrade.IsFilled())
               TransitionToState(HedgeStatus_Closed);
           }
         break;

      case HedgeStatus_Trimming:
         if(initialTrade.IsClosed() && hedgeTrade.IsFilled())
           {
            TrimClosedLeg(initialTrade, hedgeTrade);
            CalculatePnl();
            if(hedgeTrade.IsClosed())
               TransitionToState(HedgeStatus_Closed);
            else
               TransitionToState(HedgeStatus_Trimmed);
           }
         else if(hedgeTrade.IsClosed() && initialTrade.IsFilled())
           {
            TrimClosedLeg(hedgeTrade, initialTrade);
            CalculatePnl();
            if(initialTrade.IsClosed())
               TransitionToState(HedgeStatus_Closed);
            else
               TransitionToState(HedgeStatus_Trimmed);
           }
         else if(!initialTrade.IsFilled() && !initialTrade.IsPending() &&
                 !hedgeTrade.IsFilled() && !hedgeTrade.IsPending())
            TransitionToState(HedgeStatus_Closed);
         else
            TransitionToState(HedgeStatus_Balanced);
         break;

      case HedgeStatus_Trimmed:
         if((initialTrade.IsClosed() || initialTrade.IsCancelled()) &&
            (hedgeTrade.IsFilled() || hedgeTrade.IsPending()))
           {
            if(RebalanceLeg(initialTrade, true))
              {
               CalculatePnl();
               if(hedgeTrade.IsFilled() || hedgeTrade.IsPending())
                  TransitionToState(HedgeStatus_Balanced);
               else
                  TransitionToState(HedgeStatus_Closed);
              }
            else if(hedgeTrade.IsClosed() || hedgeTrade.IsCancelled())
               TransitionToState(HedgeStatus_Closed);
           }
         else if((hedgeTrade.IsClosed() || hedgeTrade.IsCancelled()) &&
                 (initialTrade.IsFilled() || initialTrade.IsPending()))
           {
            if(RebalanceLeg(hedgeTrade, false))
              {
               CalculatePnl();
               if(initialTrade.IsFilled() || initialTrade.IsPending())
                  TransitionToState(HedgeStatus_Balanced);
               else
                  TransitionToState(HedgeStatus_Closed);
              }
            else if(initialTrade.IsClosed() || initialTrade.IsCancelled())
               TransitionToState(HedgeStatus_Closed);
           }
         else if(initialTrade.IsFilled() && hedgeTrade.IsFilled())
            TransitionToState(HedgeStatus_Hedged);
         else if(initialTrade.IsPending() || hedgeTrade.IsPending())
            TransitionToState(HedgeStatus_Balanced);
         else if(!initialTrade.IsFilled() && !initialTrade.IsPending() &&
                 !hedgeTrade.IsFilled() && !hedgeTrade.IsPending())
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Closing:
         // No automatic retry; only reflect when legs have reached terminal states externally.
         if(!initialTrade.IsFilled() && !initialTrade.IsPending() &&
            !hedgeTrade.IsFilled() && !hedgeTrade.IsPending())
            TransitionToState(HedgeStatus_Closed);
         break;

      case HedgeStatus_Closed:
      case HedgeStatus_Cancelled:
         break;
     }
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::TransitionToState(HedgeStatus newStatus)
  {
   if(newStatus == status)
      return;
   HedgeStatus from = status;
   lastStatus = from;
   status = newStatus;
   LogStatusChange(from, newStatus);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::CalculatePnl()
  {
   unrealizedPNL = initialTrade.unrealizedPNL + hedgeTrade.unrealizedPNL;
   realizedPNL = _retiredRealized + initialTrade.realizedPNL + hedgeTrade.realizedPNL;
   totalPNL = realizedPNL + unrealizedPNL;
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

   _retiredRealized = 0.0;
   lastStatus = HedgeStatus_None;
   status = HedgeStatus_None;
   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
   initialTrade = new Trade();
   initialTrade.SetTradeManager(tradeManager);
   hedgeTrade = new Trade();
   hedgeTrade.SetTradeManager(tradeManager);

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
      LogHedgeError("open_failed", "open", initialTrade);
   return ok;
  }


//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
// TODO: automatic retry of a failed close is intentionally not implemented in v1;
// caller re-invokes Close() after checking the returned false.
bool HedgeTrade::Close()
  {
   LogEvent ev = Logger.Info("HedgeTrade", "close_requested");
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Emit();

   bool ok = true;
   if(initialTrade.IsFilled())
     {
      if(!initialTrade.Close())
         ok = false;
     }
   else if(initialTrade.IsPending())
     {
      if(!initialTrade.Cancel())
         ok = false;
     }

   if(hedgeTrade.IsFilled())
     {
      if(!hedgeTrade.Close())
         ok = false;
     }
   else if(hedgeTrade.IsPending())
     {
      if(!hedgeTrade.Cancel())
         ok = false;
     }

   CalculatePnl();
   bool allTerminal = (!initialTrade.IsFilled() && !initialTrade.IsPending() &&
                       !hedgeTrade.IsFilled() && !hedgeTrade.IsPending());
   if(allTerminal)
      TransitionToState(HedgeStatus_Closed);
   else if(!ok)
      TransitionToState(HedgeStatus_Closing);
   return ok;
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
      ev.Num("realized_pnl", realizedPNL, 2);
      ev.Num("total_pnl", totalPNL, 2);
      ev.Num("collected_profit", realizedPNL, 2);
     }
   ev.Emit();
  }

void HedgeTrade::LogHedgeError(string eventName, string op, Trade &failedTrade)
  {
   LogEvent ev = Logger.Error("HedgeTrade", eventName);
   ev.Str("op", op);
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Str("symbol", symbol);
   ev.Str("direction", TradeDirectionName(initialDirection));
   ev.Int("retcode", failedTrade.LastRetcode());
   ev.Str("retcode_desc", failedTrade.LastRetcodeDescription());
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

void HedgeTrade::LogTrimResult(bool ok, double volume, Trade &openLeg)
  {
   if(ok)
     {
      LogEvent ev = Logger.Info("HedgeTrade", "trimmed");
      ev.Int("initial_ticket", (long)initialTrade.ticketID);
      ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
      ev.Num("volume", volume, 2);
      ev.Num("collected_profit", realizedPNL, 2);
      ev.Emit();
     }
   else
     {
      LogEvent ev = Logger.Error("HedgeTrade", "trim_failed");
      ev.Str("op", "trim");
      ev.Int("initial_ticket", (long)initialTrade.ticketID);
      ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
      ev.Int("retcode", openLeg.LastRetcode());
      ev.Str("retcode_desc", openLeg.LastRetcodeDescription());
      ev.Num("volume", volume, 2);
      ev.Emit();
     }
  }

void HedgeTrade::LogCleanTradeClosed()
  {
   LogEvent ev = Logger.Info("HedgeTrade", "clean_trade_closed");
   ev.Int("initial_ticket", (long)initialTrade.ticketID);
   ev.Int("hedge_ticket", (long)hedgeTrade.ticketID);
   ev.Num("realized_pnl", realizedPNL, 2);
   ev.Num("total_pnl", totalPNL, 2);
   ev.Emit();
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
   _retiredRealized = 0.0;
   symbol = "";
   initialDirection = DirectionLong;
   initialHedgeDistance = 0.0;
   initialProfitDistance = 0.0;
   initialEntry = 0.0;
   initialHedgeEntry = 0.0;
   hedgeDistance = 0.0;
   profitDistance = 0.0;

   initialTrade = new Trade();
   hedgeTrade = new Trade();
   if(tradeManager != NULL)
     {
      initialTrade.SetTradeManager(tradeManager);
      hedgeTrade.SetTradeManager(tradeManager);
     }

   realizedPNL = 0.0;
   unrealizedPNL = 0.0;
   totalPNL = 0.0;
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

   // Only place/replace the hedge once the Initial Trade is filled
   if(initialTrade.IsFilled())
     {
      if(hedgeTrade.IsPending())
         hedgeTrade.Cancel();
      if(!hedgeTrade.IsFilled() && !hedgeTrade.IsPending())
         PlaceHedge(hedgeDistance);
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

   if(initialTrade.IsFilled())
     {
      if(hedgeTrade.IsPending())
         hedgeTrade.Cancel();
      if(!hedgeTrade.IsFilled() && !hedgeTrade.IsPending())
         PlaceHedge(hedgeDistance);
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
   if(initialTrade.IsFilled() || initialTrade.IsPending())
      initialTrade.SetTakeProfitRel(profitDistance);
   if(hedgeTrade.IsFilled() || hedgeTrade.IsPending())
      hedgeTrade.SetTakeProfitRel(profitDistance);
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void HedgeTrade::ResetProfitDistance()
  {
   double oldValue = profitDistance;
   profitDistance = initialProfitDistance;
   LogDistanceChange("profit_distance_changed", oldValue, profitDistance);
   if(initialTrade.IsFilled() || initialTrade.IsPending())
      initialTrade.SetTakeProfitRel(profitDistance);
   if(hedgeTrade.IsFilled() || hedgeTrade.IsPending())
      hedgeTrade.SetTakeProfitRel(profitDistance);
  }
//+------------------------------------------------------------------+

#endif
