#ifndef MQL5_LIBRARY_BASKET_HEDGE_TRADE_CLASSES_MQH
#define MQL5_LIBRARY_BASKET_HEDGE_TRADE_CLASSES_MQH

enum BasketHedgeTradeStatus
  {
   BHT_Status_None,              // Initial state
   BHT_Status_Pending,           // Limit placed, not filled
   BHT_Status_PartialFilled,     // One or more trades have filled but not all
   BHT_Status_Hedging,           // Opening new hedge for protection
   BHT_Status_Filled,            // All trades filled, hedge is open but not filled
   BHT_Status_Hedged,            // Hedge is filled
   BHT_Status_Trimming,          // Hedge or Tradebasket has reached profit target, opposing direction must be partially closed. After that go to filled again (and open a new hedge)
   BHT_Status_Cancelling,
   BHT_Status_CancellingAfterTP, // Cancel hedge if TP is hit before hedge is filled
   BHT_Status_Cancelled,

   BHT_Status_Closing,
   BHT_Status_Closed
  };

#endif
