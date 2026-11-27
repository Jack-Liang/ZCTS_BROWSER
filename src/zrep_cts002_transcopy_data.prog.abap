*&---------------------------------------------------------------------*
*& Include          ZREP_CTS002_TRANSCOPY_DATA
*&---------------------------------------------------------------------*


TYPES: BEGIN OF ts_screen
*        , s_trreq TYPE RANGE OF trkorr
        , s_trreqi TYPE RANGE OF trkorr
*        , remote TYPE char1
        , rfcdest TYPE rfcdest
        , version_ignore TYPE char1
        , toctrans TYPE char1
        , orig_mode TYPE char1
        , imp_again TYPE char1
        , ign_orig TYPE char1
        , ign_repair TYPE char1
        , ign_transtype TYPE char1
        , ign_tabletype TYPE char1
        , ign_predec TYPE char1
      , END OF ts_screen
      .

"--- log line: shown as a list when anything went wrong ----------------
TYPES: BEGIN OF ts_log
         , msgty TYPE symsgty
         , text  TYPE string
       , END OF ts_log
       .
TYPES tt_log TYPE STANDARD TABLE OF ts_log WITH DEFAULT KEY.

DATA gs_scr TYPE ts_screen.

TABLES sscrfields.

CLASS lcl_app DEFINITION DEFERRED.
DATA lo_app TYPE REF TO lcl_app.
