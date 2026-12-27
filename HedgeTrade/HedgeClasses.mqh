#ifndef MQL5_LIBRARY_HEDGE_CLASSES_MQH
#define MQL5_LIBRARY_HEDGE_CLASSES_MQH

enum HedgeStatus
{
   HedgeStatus_None,             // nothing active
   HedgeStatus_Pending,          // initial trade pending
   HedgeStatus_Filled,           // one leg filled, waiting for the other leg to be placed/active
   HedgeStatus_Balanced,         // both legs active (pending or filled)
   HedgeStatus_Hedged,           // both legs filled
   HedgeStatus_Trimming,         // trimming the losing leg
   HedgeStatus_Trimmed,          // trimmed; waiting to re-place the closed leg
   HedgeStatus_Closing,          // manual close partially failed; waiting for caller
   HedgeStatus_Closed,           // both sides closed / cancelled
   HedgeStatus_Cancelled,        // both sides cancelled / none
};

#endif
