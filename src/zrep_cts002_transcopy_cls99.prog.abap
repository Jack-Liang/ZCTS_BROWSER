*&---------------------------------------------------------------------*
*& Include          ZREP_CTS002_TRANSCOPY_CLS99
*&---------------------------------------------------------------------*

CLASS lcl_app DEFINITION.

  PUBLIC SECTION.
    METHODS constructor.
    METHODS init_texts.
    METHODS default_dest.
    METHODS start_of_sel.
    METHODS at_sel_screen.
    METHODS at_sel_screen_output.
    METHODS end_of_sel.

  PROTECTED SECTION.

  PRIVATE SECTION.
    DATA ms_scr TYPE ts_screen.
    DATA mt_log TYPE tt_log.
    DATA mv_has_error TYPE abap_bool.
    METHODS fill_from_screen.
    METHODS output_end.
    METHODS fill_toolbar_func1.
    METHODS output_log.

ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD constructor.
    fill_toolbar_func1( ).
  ENDMETHOD.

  METHOD default_dest.
    " prefill target system from DestSys config (IS_DEFAULT row)
    SELECT SINGLE rfcdest FROM ztcts002_destsys
      INTO rfcdest
      WHERE is_default = 'X'
        AND del_mark = ''.
  ENDMETHOD.

  METHOD init_texts.
    %_p_copy_%_app_%-text = '副本模式(新建TOC)'.
    %_p_orig_%_app_%-text = '本体模式(直接传输)'.
    %_toctrans_%_app_%-text = '导入到目标系统(不勾=仅推送文件并加入STMS缓冲)'.
    %_p_impagn_%_app_%-text = '再次导入传输请求'.
    %_p_orgovr_%_app_%-text = '覆盖原件'.
    %_p_repovr_%_app_%-text = '覆盖未确认修复中的对象'.
    %_p_trntyp_%_app_%-text = '忽略无效传输类型'.
    %_p_tabcls_%_app_%-text = '忽略无效表类'.
    %_p_predec_%_app_%-text = '跳过前导关系'.
    t03 = '导入选项'.
  ENDMETHOD.

  METHOD start_of_sel.

    DATA lx TYPE REF TO cx_root.
    DATA lo_toc TYPE REF TO lcl_toc.
    DATA lv_res TYPE string.
    DATA lv_txt TYPE string.

    CLEAR: mt_log, mv_has_error.

    TRY .
        fill_from_screen( ).
        lo_toc = NEW lcl_toc( ms_scr ).
        lv_res = lo_toc->sh( ).
        mt_log = lo_toc->get_log( ).
        MESSAGE |TOC finished: { lv_res }| TYPE 'S'.

      CATCH cx_root INTO lx.
        " ZCX_CTS002_DATA_ERROR / CX_SY_NO_HANDLER / anything else:
        " lcl_exc=>describe walks the PREVIOUS chain, so the real reason
        " (request number, step, tp rc, T100 text) is always visible.
        mv_has_error = abap_true.
        IF lo_toc IS BOUND.
          mt_log = lo_toc->get_log( ).
        ENDIF.
        lv_txt = lcl_exc=>describe( lx ).
        APPEND VALUE ts_log( msgty = 'E' text = lv_txt ) TO mt_log.
        MESSAGE |TOC failed: { lv_txt }| TYPE 'S'.
    ENDTRY.

  ENDMETHOD.

  METHOD end_of_sel.
    " a failure needs a scrollable, copyable list - the status bar
    " truncates after roughly one line
    IF mv_has_error = abap_true OR line_exists( mt_log[ msgty = 'E' ] ).
      output_log( ).
    ENDIF.
  ENDMETHOD.

  METHOD output_log.

    DATA ls_log TYPE ts_log.
    DATA lv_hdr TYPE string.
    DATA lv_ts TYPE string.
    DATA lv_rest TYPE string.
    DATA lv_chunk TYPE string.
    DATA lv_char TYPE c LENGTH 1.
    DATA lv_cut TYPE i.
    DATA lv_pos TYPE i.
    DATA lv_len TYPE i.
    DATA lv_first TYPE abap_bool.
    CONSTANTS lc_width TYPE i VALUE 70.

    CONCATENATE sy-datum sy-uzeit INTO lv_ts SEPARATED BY space.
    lv_hdr = |CTS002 transport of copies - log { lv_ts } user { sy-uname }|.

    WRITE: / lv_hdr.
    ULINE.
    LOOP AT mt_log INTO ls_log.
      CASE ls_log-msgty.
        WHEN 'E'.
          FORMAT COLOR COL_NEGATIVE INTENSIFIED OFF.
        WHEN 'W'.
          FORMAT COLOR COL_HEADING INTENSIFIED OFF.
        WHEN OTHERS.
          FORMAT COLOR OFF.
      ENDCASE.

      " wrap long texts by ourselves - a clipped message is the same
      " problem as no message at all
      lv_rest = ls_log-text.
      lv_first = abap_true.
      WHILE lv_rest IS NOT INITIAL.
        IF strlen( lv_rest ) > lc_width.
          " cut at the last blank inside the window, not in the middle
          " of a word
          lv_cut = lc_width.
          WHILE lv_cut > 20.
            lv_pos = lv_cut - 1.
            lv_char = lv_rest+lv_pos(1).
            IF lv_char = space.
              EXIT.
            ENDIF.
            lv_cut = lv_cut - 1.
          ENDWHILE.
          IF lv_cut <= 20.
            lv_cut = lc_width.
          ENDIF.
          lv_chunk = lv_rest(lv_cut).
          lv_len = strlen( lv_rest ) - lv_cut.
          lv_rest = lv_rest+lv_cut(lv_len).
          CONDENSE lv_rest.
        ELSE.
          lv_chunk = lv_rest.
          CLEAR lv_rest.
        ENDIF.
        IF lv_first = abap_true.
          WRITE: / ls_log-msgty, lv_chunk.
          lv_first = abap_false.
        ELSE.
          WRITE: / space, lv_chunk.
        ENDIF.
      ENDWHILE.
      FORMAT COLOR OFF.
    ENDLOOP.
    ULINE.
    WRITE: / 'tp log of the target system: STMS -> import queue -> request -> logs.'.

  ENDMETHOD.

  METHOD output_end.
    MESSAGE s000(cl) WITH '...something is done...'.
  ENDMETHOD.

  METHOD fill_from_screen.

    "    ms_scr-s_trreq = s_trreq[].
    ms_scr-s_trreqi = s_trreqi[].
*    ms_scr-remote = remote.
    ms_scr-rfcdest = rfcdest.
    ms_scr-version_ignore = vers_ign.
    ms_scr-toctrans = toctrans.
    ms_scr-orig_mode = p_orig.
    ms_scr-imp_again = p_impagn.
    ms_scr-ign_orig = p_orgovr.
    ms_scr-ign_repair = p_repovr.
    ms_scr-ign_transtype = p_trntyp.
    ms_scr-ign_tabletype = p_tabcls.
    ms_scr-ign_predec = p_predec.


  ENDMETHOD.

  METHOD at_sel_screen.

    CASE sscrfields-ucomm.
      WHEN'FC01'.
        NEW lcl_open_ext_obj( )->open_view( 'ZTCTS002_DESTSYS' ).
      WHEN 'FC02'.
        " no action
    ENDCASE.

  ENDMETHOD.

  METHOD at_sel_screen_output.
    LOOP AT SCREEN.
      IF screen-name = 'RFCDEST'.
        screen-required = '2'.
        MODIFY SCREEN.
        CONTINUE.
      ENDIF.
      " import options grey out unless "import to target" is checked
      IF screen-group1 = 'MOP'.
        IF toctrans = abap_true.
          screen-input = '1'.
        ELSE.
          screen-input = '0'.
        ENDIF.
        MODIFY SCREEN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD fill_toolbar_func1.
    sscrfields-functxt_01 = 'TargetSys (ZTCTS002_DESTSYS)'.
  ENDMETHOD.
ENDCLASS.
