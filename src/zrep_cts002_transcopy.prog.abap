*&---------------------------------------------------------------------*
*& 2026-11-27 error handling reworked: every failure names the step,
*& the request, the return code and the text of the underlying
*& CTS/RFC/tp error (see CLS01 header). Report is $TMP - no transport.
*&---------------------------------------------------------------------*
REPORT ZREP_CTS002_TRANSCOPY.

INCLUDE ZREP_CTS002_TRANSCOPY_data IF FOUND.
INCLUDE ZREP_CTS002_TRANSCOPY_scrn IF FOUND.


INCLUDE ZREP_CTS002_TRANSCOPY_cls01 IF FOUND. " do transport copy
INCLUDE ZREP_CTS002_TRANSCOPY_cls02 IF FOUND. " viem maintain
INCLUDE ZREP_CTS002_TRANSCOPY_cls99 IF FOUND. " app central in

INCLUDE ZREP_CTS002_TRANSCOPY_evnt IF FOUND.
