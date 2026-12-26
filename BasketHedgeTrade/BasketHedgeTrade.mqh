//+------------------------------------------------------------------+
//|                                                           Vertex |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#include <MQL5_Library\BasketHedgeTrade\BasketHedgeTradeClasses.mqh>



//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class BasketHedgeTrade
  {
private:
   // Core Components
   CTrade            tradeManager;
   TradeBasket       basket;      // De DCA-positie (meerdere entries)
   Trade             hedge;       // De beschermende hedge (single entry)


   // Configuratie
   double            hedgeTriggerDist; // Distance from Avg Entry to trigger hedge
   double            hedgeProfitTarget;// TP distance for the hedge

   // Internal
   BasketHedgeTradeStatus status;
   BasketHedgeTradeStatus lastStatus;
   bool              _onStateEntry;
   bool              OnStateEntry() {  bool retVal = _onStateEntry; _onStateEntry = false; return retVal;}
   void              UpdateStatus();
   void              TransitionToState(BasketHedgeTradeStatus newStatus);

   // Internal Logic
   void              UpdateBasket();
   void              UpdateHedge();
   void              CheckHedgeTrigger();
   void              ExecuteTrim();

public:
                     BasketHedgeTrade(CTrade &_manager);

   // Initialization
   void              Start(string _symbol, TradeDirection _direction, double _initialVolume);

   // Action Methods
   void              AddDCA(double _vol, double _price); // Handmatig DCA toevoegen
   void              ForceHedge();                     // Handmatig hedge forceren
   void              Update();                         // Belangrijkste loop

   // Data Access
   double            GetTotalPNL();
   double            GetBasketPNL();
   double            GetHedgePNL();
   double            GetAvgEntry();
   bool              IsHedged() { return status == BHT_Status_Hedged; }
   bool              IsClosed() { return status == BHT_Status_Closed; }

   // Manual Overrides
   void              CloseAll();
  };

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void BasketHedgeTrade::TransitionToState(BasketHedgeTradeStatus newStatus)
  {
   _onStateEntry = true;
   lastStatus = status;
   status = newStatus;
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void BasketHedgeTrade::UpdateStatus()
  {
   switch(status)
     {
      case BHT_Status_None:
         if(basket.IsOpened())
            TransitionToState(BHT_Status_Open);
         break;
      case BHT_Status_Open:
         if(basket.IsPartialFilled() || basket.IsFilled())
            TransitionToState(BHT_Status_Hedging);
         break;

      case BHT_Status_Hedging:
         if(hedge.IsOpened())
           {
            if(basket.IsPartialFilled())
               TransitionToState(BHT_Status_PartialFilled);
            else
               if(basket.IsFilled())
                  TransitionToState(BHT_Status_Filled);
           }
         else
            if(hedge.IsFilled() && basket.IsFilled())
               TransitionToState(BHT_Status_Hedged);
         break;

      case BHT_Status_PartialFilled:
         if(basket.IsFilled())
            TransitionToState(BHT_Status_Filled);
         else
            if(basket.IsFilled() && hedge.IsFilled())
               TransitionToState(BHT_Status_Hedged);
         break;
         
      case BHT_Status_Filled:
         if(hedge.IsFilled())
            TransitionToState(BHT_Status_Hedged);
            break;
            
      case BHT_Status_Hedged:
         if(hedge.IsClosed() || basket.IsClosed())
            TransitionToState(BHT_Status_Trimming);
            
      case BHT_Status_Trimming:
         if(condition)
           {
            
           }
      case BHT_Status_Cancelling:
         break;
      case BHT_Status_CancellingAfterTP:
         break;
      case BHT_Status_Cancelled:
         break;
      case BHT_Status_Closing:
         break;
      case BHT_Status_Closed:
         break;
     }
  }
//+------------------------------------------------------------------+
