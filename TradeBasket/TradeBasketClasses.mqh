#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

#ifndef MQL5_LIBRARY_TRADE_BASKET_CLASSES_MQH
#define MQL5_LIBRARY_TRADE_BASKET_CLASSES_MQH

enum TradeBasketStatus
  {
   BasketStatus_None,
   BasketStatus_Pending,
   BasketStatus_PartialFilled,
   BasketStatus_Filled,
   BasketStatus_Closed,
   BasketStatus_Cancelled
  };

#endif
