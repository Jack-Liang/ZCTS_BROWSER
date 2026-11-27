*&---------------------------------------------------------------------*
*& Include          ZREP_CTS002_TRANSCOPY_CLS01
*&---------------------------------------------------------------------*
*& IMPORTANT (root cause of the old "no reason" message):
*&   ZCX_CTS002_DATA_ERROR is a CX_STATIC_CHECK exception. If it is raised
*&   inside a method that does NOT declare it in its RAISING clause, the
*&   compiler only warns, and at RUNTIME the kernel replaces it with
*&   CX_SY_NO_HANDLER at the method boundary. The real reason then only
*&   survives in ->PREVIOUS, and get_text( ) shows the useless text
*&   "类型 ZCX_CTS002_DATA_ERROR 出现异常，但既没有进行局部处理...".
*&   => every method that raises must declare RAISING, and the caller must
*&      still walk the PREVIOUS chain (see lcl_exc=>describe).
*&---------------------------------------------------------------------*

"--- exception text helper --------------------------------------------
CLASS lcl_exc DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS describe
      IMPORTING ix            TYPE REF TO cx_root
      RETURNING VALUE(rv_txt) TYPE string.
  PRIVATE SECTION.
    CLASS-METHODS class_name
      IMPORTING ix            TYPE REF TO cx_root
      RETURNING VALUE(rv_cls) TYPE string.
ENDCLASS.

CLASS lcl_exc IMPLEMENTATION.

  METHOD class_name.
    DATA lo TYPE REF TO object.
    lo ?= ix.
    IF lo IS BOUND.
      rv_cls = cl_abap_classdescr=>get_class_name( lo ).
      IF rv_cls CP '\CLASS=*'.
        rv_cls = rv_cls+7.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD describe.

    DATA lv_cls  TYPE string.
    DATA lv_own  TYPE string.
    DATA lv_txt  TYPE string.
    DATA lv_long TYPE string.
    DATA lv_prev TYPE string.
    DATA lx      TYPE REF TO zcx_cts002_data_error.

    IF ix IS NOT BOUND.
      rv_txt = 'unknown error'.
      RETURN.
    ENDIF.

    lv_cls = class_name( ix ).

    " our own exception carries the readable text in DESCR
    TRY.
        lx ?= ix.
        lv_own = lx->descr.
      CATCH cx_sy_move_cast_error.
    ENDTRY.

    IF lv_own IS NOT INITIAL.
      lv_txt = lv_own.
    ELSE.
      lv_txt = ix->get_text( ).
      " generic one-word text or kernel exception -> details are in the
      " long text (e.g. CX_SY_CONVERSION_NO_NUMBER, CX_SY_OPEN_SQL_DB)
      IF strlen( lv_txt ) <= 12 OR lv_cls CP 'CX_SY_*' OR lv_cls CP 'CX_ROOT'.
        lv_long = ix->get_longtext( ).
        REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_long WITH space.
        REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>newline IN lv_long WITH space.
        CONDENSE lv_long.
        IF strlen( lv_long ) > 200.
          lv_long = lv_long(200) && `...`.
        ENDIF.
        IF lv_long IS NOT INITIAL.
          lv_txt = COND string( WHEN lv_txt IS INITIAL THEN lv_long
                                ELSE |{ lv_txt } - { lv_long }| ).
        ENDIF.
      ENDIF.
      IF lv_txt IS INITIAL.
        lv_txt = lv_cls.
      ELSE.
        lv_txt = |{ lv_cls }: { lv_txt }|.
      ENDIF.
    ENDIF.

    " CX_SY_NO_HANDLER only knows the wrapped exception - the readable
    " reason sits in PREVIOUS. If we already had our own DESCR there is
    " nothing to recover, so do not repeat the same sentence twice.
    IF ix->previous IS BOUND AND lv_own IS INITIAL.
      lv_prev = describe( ix->previous ).
      IF lv_prev IS NOT INITIAL AND lv_prev <> lv_txt.
        IF find( val = lv_txt sub = lv_prev ) >= 0.
          rv_txt = lv_txt.
          RETURN.
        ENDIF.
        rv_txt = |{ lv_txt } <- { lv_prev }|.
        RETURN.
      ENDIF.
    ENDIF.

    rv_txt = lv_txt.

  ENDMETHOD.

ENDCLASS.

"--- transport of copies ----------------------------------------------
CLASS lcl_toc DEFINITION.

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING is_scr TYPE ts_screen.

    METHODS sh
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    " detailed log - the report shows it when something failed
    METHODS get_log
      RETURNING VALUE(rt_log) TYPE tt_log.

  PROTECTED SECTION.

  PRIVATE SECTION.

    CONSTANTS: BEGIN OF mc_trstatus
            ,   modifiable TYPE trstatus VALUE 'D'
            ,   protected TYPE trstatus VALUE 'L'
            ,   release_started TYPE trstatus VALUE 'O'
            ,   released TYPE trstatus VALUE 'R'
            ,   released_with_protection TYPE trstatus VALUE 'N'
        , END OF mc_trstatus
        .

    DATA ms_scr TYPE REF TO ts_screen.
    DATA ms_target_sys TYPE ztcts002_destsys.
    DATA mv_step TYPE string.
    DATA mt_log TYPE tt_log.

    METHODS set_step
      IMPORTING iv_step TYPE string.

    METHODS add_log
      IMPORTING iv_msgty TYPE symsgty
                iv_text  TYPE string.

    METHODS fill_target_sys_info
      RAISING zcx_cts002_data_error.

    METHODS do_toc_n_send
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS send_original
      CHANGING ct_e070 TYPE e070_t
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS fill_e070
      CHANGING ct_e070 TYPE e070_t.

    METHODS create_copy
      IMPORTING it_e070 TYPE e070_t
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS get_text4copy_req
      IMPORTING it_e070       TYPE e070_t
      RETURNING VALUE(rv_val) TYPE string.

    METHODS put_objects2request
      IMPORTING it_e070   TYPE e070_t
                iv_req_id TYPE trkorr
      RAISING zcx_cts002_data_error.

    METHODS release_request
      IMPORTING iv_req_id TYPE trkorr
      RAISING zcx_cts002_data_error.

    METHODS transport_request
      IMPORTING iv_req_id TYPE trkorr
                iv_import_mode TYPE int1 DEFAULT 2
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS transport_via_tms
      IMPORTING is_e070 TYPE e070
                iv_import_mode TYPE int1 DEFAULT 2
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS tms_in_remote_sys
      IMPORTING is_e070 TYPE e070
                iv_import_mode TYPE int1 DEFAULT 2
      RETURNING VALUE(rv_result) TYPE string
      RAISING zcx_cts002_data_error.

    METHODS transfer_files
      IMPORTING is_e070 TYPE e070
      RAISING zcx_cts002_data_error.

    METHODS status_text
      IMPORTING iv_status       TYPE trstatus
      RETURNING VALUE(rv_text)  TYPE string.

    " TRINT_RELEASE_REQUEST / TR_COPY_COMM return codes in plain words -
    " "rc=8" alone tells nobody what to fix
    METHODS release_rc_text
      IMPORTING iv_rc           TYPE i
      RETURNING VALUE(rv_text)  TYPE string.

    METHODS copy_rc_text
      IMPORTING iv_rc           TYPE i
      RETURNING VALUE(rv_text)  TYPE string.

ENDCLASS.


CLASS lcl_toc IMPLEMENTATION.

  METHOD constructor.
    ms_scr = REF #( is_scr ).
  ENDMETHOD.

  METHOD get_log.
    rt_log = mt_log.
  ENDMETHOD.

  METHOD set_step.
    mv_step = iv_step.
  ENDMETHOD.

  METHOD add_log.
    APPEND VALUE ts_log( msgty = iv_msgty
                         text  = iv_text ) TO mt_log.
  ENDMETHOD.

  METHOD status_text.
    CASE iv_status.
      WHEN mc_trstatus-modifiable.
        rv_text = |D = modifiable (not released)|.
      WHEN mc_trstatus-protected.
        rv_text = |L = protected|.
      WHEN mc_trstatus-release_started.
        rv_text = |O = release started|.
      WHEN mc_trstatus-released.
        rv_text = |R = released|.
      WHEN mc_trstatus-released_with_protection.
        rv_text = |N = released with protection|.
      WHEN OTHERS.
        rv_text = iv_status.
    ENDCASE.
  ENDMETHOD.

  METHOD release_rc_text.
    CASE iv_rc.
      WHEN 1.
        rv_text = 'CTS initialization failure'.
      WHEN 2.
        rv_text = 'enqueue failed - request is locked (SM12)'.
      WHEN 3.
        rv_text = 'no authorization for release (S_CTS_ADMI)'.
      WHEN 4.
        rv_text = 'invalid request'.
      WHEN 5.
        rv_text = 'request already released'.
      WHEN 6.
        rv_text = 'release repeated too early'.
      WHEN 7.
        rv_text = 'object lock error'.
      WHEN 8.
        rv_text = 'object check error - objects not active/generated or still locked'.
      WHEN 9.
        rv_text = 'documentation missing'.
      WHEN 10.
        rv_text = 'database access error'.
      WHEN 11.
        rv_text = 'cancelled by user'.
      WHEN 12.
        rv_text = 'export failed (tp / cofile) - check STMS export log'.
      WHEN 13.
        rv_text = 'object check has to be executed'.
      WHEN 14.
        rv_text = 'release only possible in background mode'.
      WHEN 15.
        rv_text = 'release only possible in background mode (with object check)'.
      WHEN 16.
        rv_text = 'error in export methods'.
      WHEN 17.
        rv_text = 'object language error'.
      WHEN OTHERS.
        rv_text = 'see TRINT_RELEASE_REQUEST documentation'.
    ENDCASE.
  ENDMETHOD.

  METHOD copy_rc_text.
    CASE iv_rc.
      WHEN 1.
        rv_text = 'database access error'.
      WHEN 2.
        rv_text = 'source request does not exist'.
      WHEN 3.
        rv_text = 'target request is a repair request'.
      WHEN 4.
        rv_text = 'target request is locked'.
      WHEN 5.
        rv_text = 'target request does not exist'.
      WHEN 6.
        rv_text = 'target request already released'.
      WHEN 7.
        rv_text = 'you are not the owner'.
      WHEN 8.
        rv_text = 'no authorization'.
      WHEN 9.
        rv_text = 'wrong client'.
      WHEN 10.
        rv_text = 'wrong request category'.
      WHEN 11.
        rv_text = 'object is not patchable'.
      WHEN OTHERS.
        rv_text = 'see TR_COPY_COMM documentation'.
    ENDCASE.
  ENDMETHOD.

  METHOD sh.

    DATA lx_zcx TYPE REF TO zcx_cts002_data_error.
    DATA lx_root TYPE REF TO cx_root.

    TRY.
        set_step( 'check target system (ZTCTS002_DESTSYS)' ).
        fill_target_sys_info( ).

        rv_result = do_toc_n_send( ).

      CATCH zcx_cts002_data_error INTO lx_zcx.
        " keep the step that failed - "which part" is half of the answer
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr    = COND string( WHEN mv_step IS INITIAL THEN lx_zcx->descr
                                   ELSE |{ mv_step }: { lx_zcx->descr }| )
            previous = lx_zcx.

      CATCH cx_root INTO lx_root.
        " unexpected (dump-class) error - never let it surface without text
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr    = COND string( WHEN mv_step IS INITIAL THEN lcl_exc=>describe( lx_root )
                                   ELSE |{ mv_step }: { lcl_exc=>describe( lx_root ) }| )
            previous = lx_root.
    ENDTRY.

  ENDMETHOD.

  METHOD fill_target_sys_info.

    DATA lt_destsys TYPE STANDARD TABLE OF ztcts002_destsys.

    IF ms_scr->rfcdest IS INITIAL.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |No rfcdest is provided. Could not transport anything|.
    ENDIF.

    SELECT mandt rfcdest target_sys descr del_mark is_default
      FROM ztcts002_destsys
      INTO TABLE lt_destsys
      WHERE rfcdest = ms_scr->rfcdest
        AND del_mark = abap_false.

    DELETE lt_destsys WHERE rfcdest IS INITIAL OR target_sys IS INITIAL.

    IF lt_destsys IS INITIAL.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |Rfcdest { ms_scr->rfcdest } has no valid mapping in DestSys (tab ZTCTS002_DESTSYS) |.
    ENDIF.

    ms_target_sys = VALUE #( lt_destsys[ 1 ] OPTIONAL ).

    add_log( iv_msgty = 'S'
             iv_text = |target system { ms_target_sys-target_sys } / rfcdest { ms_target_sys-rfcdest } ({ ms_target_sys-descr })| ).

  ENDMETHOD.

  METHOD do_toc_n_send.

    DATA lt_e070 TYPE STANDARD TABLE OF e070.
    DATA lv_cnt TYPE i.
    DATA lv_mode_txt TYPE string.

    IF ms_scr->s_trreqi[] IS INITIAL.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |No request selected - fill field "Task/Request" first |.
    ENDIF.

    set_step( 'read request headers (E070)' ).
    fill_e070( CHANGING ct_e070 = lt_e070 ).

    lv_cnt = lines( lt_e070 ).

    IF lv_cnt = 0.
      IF ms_scr->orig_mode = abap_true.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |No RELEASED request found - original mode requires released requests (transport files only exist after release)|.
      ELSE.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |No transportable request found - status of the selected request(s) is neither D, L nor R (check SE01 / SE09)|.
      ENDIF.
    ENDIF.

    lv_mode_txt = COND string( WHEN ms_scr->orig_mode = abap_true
                               THEN 'original (transport the request itself)'
                               ELSE 'copy (create TOC)' ).

    DATA lv_imp_txt TYPE string.
    lv_imp_txt = COND string( WHEN ms_scr->toctrans = abap_true
                              THEN 'yes'
                              ELSE 'no (buffer only)' ).

    add_log( iv_msgty = 'S'
             iv_text = |{ lv_cnt } request(s) selected, mode { lv_mode_txt }, import to { ms_target_sys-target_sys } = { lv_imp_txt }| ).

    IF ms_scr->orig_mode = abap_true.
      set_step( 'transport original request(s)' ).
      rv_result = send_original( CHANGING ct_e070 = lt_e070 ).
    ELSE.
      set_step( 'create transport of copies (TOC)' ).
      rv_result = create_copy( lt_e070 ).
    ENDIF.

  ENDMETHOD.

  METHOD fill_e070.

    IF ms_scr IS INITIAL.
      RETURN.
    ENDIF.

    CLEAR ct_e070.

    IF ms_scr->orig_mode = abap_true.
      " original mode: files only exist for RELEASED requests
      SELECT * FROM e070
      INTO TABLE ct_e070
      WHERE trkorr IN ms_scr->s_trreqi
      AND trstatus = mc_trstatus-released
      ORDER BY PRIMARY KEY
      .
    ELSE.
      SELECT * FROM e070
      INTO TABLE ct_e070
      WHERE trkorr IN ms_scr->s_trreqi
      AND trstatus IN
        (mc_trstatus-modifiable, mc_trstatus-protected, mc_trstatus-released)
      ORDER BY PRIMARY KEY
      .
    ENDIF.

  ENDMETHOD.

  METHOD send_original.
    " Transport the ORIGINAL released requests: push files to the
    " target and (optionally) buffer+import. No copy request is created.
    " toctrans checkbox: X = buffer+import (mode 2), space = buffer only (mode 3).
    DATA ls_e070 TYPE e070.
    DATA lv_mode TYPE int1.
    DATA lv_res TYPE string.
    DATA lv_err_cnt TYPE i.
    DATA lv_cnt TYPE i.
    DATA lx_zcx TYPE REF TO zcx_cts002_data_error.

    lv_cnt = lines( ct_e070 ).
    lv_mode = COND int1( WHEN ms_scr->toctrans = abap_true THEN 2 ELSE 3 ).

    LOOP AT ct_e070 INTO ls_e070.

      set_step( |transfer + import { ls_e070-trkorr }| ).
      CLEAR lv_res.

      " one bad request must not stop the remaining ones
      TRY.
          lv_res = tms_in_remote_sys( is_e070 = ls_e070
                                      iv_import_mode = lv_mode ).
          add_log( iv_msgty = 'S' iv_text = |{ ls_e070-trkorr }: { lv_res }| ).
        CATCH zcx_cts002_data_error INTO lx_zcx.
          lv_err_cnt = lv_err_cnt + 1.
          lv_res = |FAILED - { lx_zcx->descr }|.
          add_log( iv_msgty = 'E' iv_text = |{ ls_e070-trkorr }: { lv_res }| ).
      ENDTRY.

      IF rv_result IS NOT INITIAL.
        rv_result = |{ rv_result }; |.
      ENDIF.
      rv_result = |{ rv_result }{ ls_e070-trkorr }: { lv_res }|.

    ENDLOOP.

    IF lv_err_cnt > 0.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |{ lv_err_cnt } of { lv_cnt } request(s) failed - see the result list for the details|.
    ENDIF.

  ENDMETHOD.

  METHOD create_copy.

    DATA lv_text TYPE trexreqhd-text.

    DATA lv_req_type TYPE trfunction VALUE 'T'.
    DATA lv_req_id TYPE  trkorr.
    DATA ls_req_header TYPE  trexreqhd.
    DATA ls_msg TYPE tr004-msgtext.
    DATA lv_exception TYPE tr007-exception.
    DATA lv_cnt TYPE i.
    DATA lv_mode TYPE int1.
    DATA lx_zcx TYPE REF TO zcx_cts002_data_error.
    DATA lx_root TYPE REF TO cx_root.

    lv_cnt = lines( it_e070 ).
    lv_text = get_text4copy_req( it_e070 ).

    set_step( 'create TOC request (TR_EXT_CREATE_REQUEST)' ).
    CALL FUNCTION 'TR_EXT_CREATE_REQUEST'
      EXPORTING
        iv_request_type = lv_req_type    " Type of request; KTW are possible
        iv_target       = ms_target_sys-target_sys " Only Type T: Transport target of a request
        iv_author       = sy-uname    " Owner of request
        iv_text         = lv_text    " Short text describing R/3 Repository objects
*       iv_req_attr     =     " Request attribute
*       iv_attr_ref     =     " Attribute value
      IMPORTING
        es_req_id       = lv_req_id
        es_req_header   = ls_req_header
        es_msg          = ls_msg
        ev_exception    = lv_exception.     " Name of exception

    IF lv_exception IS NOT INITIAL OR lv_req_id IS INITIAL.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |Create TOC request failed: exception=[{ lv_exception }] message=[{ ls_msg }] target={ ms_target_sys-target_sys }|.
    ENDIF.

    add_log( iv_msgty = 'S'
             iv_text = |TOC { lv_req_id } created for { lv_cnt } original request(s) - { lv_text }| ).

    " from here on the TOC exists: if anything fails it stays in status D
    " and has to be cleaned up manually - say so instead of hiding it
    TRY.
        put_objects2request( EXPORTING it_e070   = it_e070
                                       iv_req_id = lv_req_id ).

        release_request( lv_req_id ).

        " transfer + buffer always; the checkbox only decides whether the
        " import step runs (mode 2 = buffer+import, mode 3 = buffer only).
        lv_mode = COND int1( WHEN ms_scr->toctrans = abap_true THEN 2 ELSE 3 ).
        rv_result = |{ lv_req_id }: { transport_request( EXPORTING iv_req_id = lv_req_id
                                                                   iv_import_mode = lv_mode ) }|.

        add_log( iv_msgty = 'S' iv_text = rv_result ).

      CATCH zcx_cts002_data_error INTO lx_zcx.
        add_log( iv_msgty = 'E'
                 iv_text = |TOC { lv_req_id } was created but NOT released/imported - delete it in SE09/SE01 (request { lv_req_id }) or release it manually| ).
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr    = |TOC { lv_req_id }: { lx_zcx->descr }|
            previous = lx_zcx.

      CATCH cx_root INTO lx_root.
        add_log( iv_msgty = 'E'
                 iv_text = |TOC { lv_req_id } was created but the next step crashed - delete it in SE09/SE01 (request { lv_req_id })| ).
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr    = |TOC { lv_req_id }: { lcl_exc=>describe( lx_root ) }|
            previous = lx_root.
    ENDTRY.

  ENDMETHOD.

  METHOD get_text4copy_req.
    DATA lv_add_txt TYPE string.

    DATA lt_e07t TYPE STANDARD TABLE OF e07t.

    FIELD-SYMBOLS <fs_e07t> TYPE e07t.

    rv_val = `TOC:` && sy-uname && `_` && sy-uzeit.

    IF lines( it_e070 ) > 1.

      lv_add_txt = |:{ lines( it_e070 ) } orig.requests |.
    ELSE.

      SELECT trkorr langu as4text
      FROM e07t
      INTO TABLE lt_e07t
      FOR ALL ENTRIES IN it_e070
      WHERE trkorr EQ it_e070-trkorr
      .

      lv_add_txt = VALUE #( lt_e07t[ langu = sy-langu ]-as4text OPTIONAL ).
      IF lv_add_txt IS INITIAL.
        lv_add_txt = VALUE #( lt_e07t[ 1 ]-as4text OPTIONAL ).
      ENDIF.

    ENDIF.

    rv_val = rv_val && lv_add_txt.

  ENDMETHOD.


  METHOD put_objects2request.

    DATA lv_err_msg TYPE string.
    DATA lv_err_all TYPE string.
    DATA lv_err_count TYPE i.
    DATA lv_msg_txt TYPE string.
    DATA lv_obj_cnt TYPE i.
    DATA lt_src TYPE STANDARD TABLE OF trkorr.
    DATA lv_src TYPE trkorr.
    DATA lv_src_list TYPE string.
    DATA lv_rc TYPE i.

    " Source list = main requests + their subtasks. Objects created in
    " tasks are recorded under the TASK number in E071, so copying only
    " the main request produced an empty ToC (observed in production).
    LOOP AT it_e070 INTO DATA(ls_src_req).
      APPEND ls_src_req-trkorr TO lt_src.
      lv_src_list = COND string( WHEN lv_src_list IS INITIAL THEN ls_src_req-trkorr
                                 ELSE |{ lv_src_list }, { ls_src_req-trkorr }| ).
      SELECT trkorr FROM e070
        APPENDING TABLE lt_src
        WHERE strkorr = ls_src_req-trkorr.
    ENDLOOP.

    SORT lt_src.
    DELETE ADJACENT DUPLICATES FROM lt_src.

    LOOP AT lt_src INTO lv_src.

      CALL FUNCTION 'TR_COPY_COMM'
        EXPORTING
          wi_dialog                = 'X'    " Flag, whether information messages sent
          wi_trkorr_from           = lv_src    " Initial correction number
          wi_trkorr_to             = iv_req_id    " Target correction number
          wi_without_documentation = abap_false    " Flag, documentation is not to be copied
        EXCEPTIONS
          db_access_error          = 1
          trkorr_from_not_exist    = 2
          trkorr_to_is_repair      = 3
          trkorr_to_locked         = 4
          trkorr_to_not_exist      = 5
          trkorr_to_released       = 6
          user_not_owner           = 7
          no_authorization         = 8
          wrong_client             = 9
          wrong_category           = 10
          object_not_patchable     = 11
          OTHERS                   = 12.
      IF sy-subrc <> 0.
        lv_rc = sy-subrc.
        lv_err_count = lv_err_count + 1.
        CLEAR lv_err_msg.
        MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
                   WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4
                   INTO lv_err_msg.
        IF lv_err_msg IS INITIAL.
          " no T100 text -> at least say what the return code means
          lv_err_msg = |no message text from TR_COPY_COMM|.
        ENDIF.
        lv_msg_txt = |{ lv_src }: rc={ lv_rc } ({ copy_rc_text( lv_rc ) }) { lv_err_msg }|.
        add_log( iv_msgty = 'E' iv_text = lv_msg_txt ).
        IF lv_err_all IS INITIAL.
          lv_err_all = lv_msg_txt.
        ENDIF.
      ELSE.
        add_log( iv_msgty = 'S' iv_text = |objects of { lv_src } copied into { iv_req_id }| ).
      ENDIF.

    ENDLOOP.

    IF lv_err_count > 0.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |TR_COPY_COMM: { lv_err_count } of { lines( lt_src ) } request(s) not copied - first error: { lv_err_all }|.
    ENDIF.

    " an empty TOC makes the release fail with a cryptic message later on
    SELECT COUNT( * ) FROM e071 INTO lv_obj_cnt WHERE trkorr = iv_req_id.
    IF lv_obj_cnt = 0.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |TOC { iv_req_id } is empty - source request(s) { lv_src_list } contain no transportable objects|.
    ENDIF.

    add_log( iv_msgty = 'S' iv_text = |TOC { iv_req_id } now contains { lv_obj_cnt } object entr(ies)| ).

  ENDMETHOD.


  METHOD release_request.

    DATA lv_as_background_job TYPE char1.
    DATA lv_success_message TYPE char1.
    DATA lv_without_locking TYPE char1 VALUE abap_true.
    DATA lv_without_objects_check TYPE char1 .
    DATA lv_display_export_log TYPE char1.
    DATA lt_messages               TYPE ctsgerrmsgs.
    DATA ls_message                TYPE ctsgerrmsg.
    DATA lv_rel_err TYPE string.
    DATA lv_rel_msg TYPE string.
    DATA lv_msg_cnt TYPE i.
    DATA lv_rc TYPE i.

*"     REFERENCE(ES_REQUEST) TYPE  TRWBO_REQUEST
*"     REFERENCE(ET_DELETED_TASKS) TYPE  TRWBO_T_E070
*"     REFERENCE(ET_MESSAGES) TYPE  CTSGERRMSGS

    CALL FUNCTION 'CTS_LOCK_TRKORR'        " eclipse compatible locking...
      EXPORTING
        iv_trkorr = iv_req_id
      EXCEPTIONS
        OTHERS    = 1.
    IF sy-subrc  =    1.
      " used to RETURN silently -> the 300s polling below then reported a
      " completely misleading "not released in time" error
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |{ iv_req_id } is locked by another user/process (CTS_LOCK_TRKORR failed) - check SM12/SE09 and retry|.
    ENDIF.

    "  lv_as_background_job = abap_true. " ????


    CALL FUNCTION 'Z_CTS002_TRREQ_EXCL_VERGEN_UPD'
      IN UPDATE TASK.

*---call trint_release_request------------------------------------------
    CLEAR lt_messages.
    CALL FUNCTION 'TRINT_RELEASE_REQUEST'
      EXPORTING
        iv_trkorr                   = iv_req_id
  "     iv_dialog                   = abap_true
        iv_dialog                   = abap_false
        iv_as_background_job        = lv_as_background_job
        iv_success_message          = lv_success_message
        iv_without_objects_check    = lv_without_objects_check
        iv_without_locking          = lv_without_locking
        iv_display_export_log       = lv_display_export_log
      IMPORTING
*       es_request                  = es_request
*       et_deleted_tasks            = et_deleted_tasks
        et_messages                 = lt_messages
      EXCEPTIONS
        cts_initialization_failure  = 1
        enqueue_failed              = 2
        no_authorization            = 3
        invalid_request             = 4
        request_already_released    = 5
        repeat_too_early            = 6
        object_lock_error           = 7
        object_check_error          = 8
        docu_missing                = 9
        db_access_error             = 10
        action_aborted_by_user      = 11
        export_failed               = 12
        execute_objects_check       = 13
        release_in_bg_mode          = 14
        release_in_bg_mode_w_objchk = 15
        error_in_export_methods     = 16
        object_lang_error           = 17.

    IF sy-subrc <> 0.
      lv_rc = sy-subrc.
      lv_rel_err = |rc={ lv_rc } ({ release_rc_text( lv_rc ) })|.
      " collect up to 3 messages - the first one alone is often just
      " "check the log", the second one carries the real cause
      LOOP AT lt_messages INTO ls_message.
        lv_msg_cnt = lv_msg_cnt + 1.
        CLEAR lv_rel_msg.
        IF ls_message-msgid IS NOT INITIAL AND ls_message-msgno IS NOT INITIAL.
          MESSAGE ID ls_message-msgid TYPE 'S' NUMBER ls_message-msgno
            WITH ls_message-msgv1 ls_message-msgv2 ls_message-msgv3 ls_message-msgv4
            INTO lv_rel_msg.
        ENDIF.
        IF lv_rel_msg IS INITIAL.
          lv_rel_msg = |{ ls_message-msgv1 } { ls_message-msgv2 } { ls_message-msgv3 } { ls_message-msgv4 }|.
          CONDENSE lv_rel_msg.
        ENDIF.
        IF lv_rel_msg IS NOT INITIAL.
          lv_rel_err = |{ lv_rel_err } / { lv_rel_msg }|.
        ENDIF.
        IF lv_msg_cnt >= 3.
          EXIT.
        ENDIF.
      ENDLOOP.
      add_log( iv_msgty = 'E' iv_text = |release { iv_req_id } failed: { lv_rel_err }| ).
      CALL FUNCTION 'CTS_UNLOCK_TRKORR'
        EXPORTING
          iv_trkorr = iv_req_id
        EXCEPTIONS
          OTHERS    = 0.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |Release { iv_req_id } failed: { lv_rel_err }|.
    ENDIF.

    add_log( iv_msgty = 'S' iv_text = |{ iv_req_id } released| ).

*---dequeue request-----------------------------------------------------
    CALL FUNCTION 'CTS_UNLOCK_TRKORR'
      EXPORTING
        iv_trkorr = iv_req_id
      EXCEPTIONS
        OTHERS    = 0.


  ENDMETHOD.                    "release_request

  METHOD transport_request.

    CONSTANTS lc_timeout TYPE i VALUE 300.  " seconds

    DATA ls_e070 TYPE e070.
    DATA lv_waited TYPE i.
    DATA lv_status TYPE trstatus.
    DATA lv_status_txt TYPE string.
    DATA lv_sys TYPE string.

    " TRINT_RELEASE_REQUEST already returned; this polling is belt-and-braces.
    " The timeout guard prevents an endless hang when a release stalls.
    WHILE lv_waited < lc_timeout.
      SELECT SINGLE * FROM e070
        INTO ls_e070
        WHERE trkorr  = iv_req_id
          AND trstatus = mc_trstatus-released.
      IF sy-subrc EQ 0.
        rv_result = transport_via_tms( EXPORTING is_e070 = ls_e070
                                                 iv_import_mode = iv_import_mode ).
        RETURN.
      ENDIF.
      IF lv_waited = 0.
        " log once that we are waiting, otherwise a long hang looks dead
        SELECT SINGLE trstatus FROM e070 INTO lv_status WHERE trkorr = iv_req_id.
        lv_status_txt = status_text( lv_status ).
        add_log( iv_msgty = 'W'
                 iv_text = |{ iv_req_id } is not released yet ({ lv_status_txt }) - waiting up to { lc_timeout }s| ).
      ENDIF.
      ADD 1 TO lv_waited.
      WAIT UP TO 1 SECONDS.
    ENDWHILE.

    SELECT SINGLE trstatus FROM e070 INTO lv_status WHERE trkorr = iv_req_id.
    lv_status_txt = status_text( lv_status ).
    lv_sys = ms_target_sys-target_sys.

    RAISE EXCEPTION TYPE zcx_cts002_data_error
      EXPORTING
        descr = |{ iv_req_id } still not released after { lc_timeout }s (status { lv_status_txt }) - nothing was imported into { lv_sys }|.

  ENDMETHOD.

  METHOD transport_via_tms.
    "       IMPORTING is_e070 TYPE e070.

    rv_result = tms_in_remote_sys( is_e070 = is_e070
                                   iv_import_mode = iv_import_mode ).

  ENDMETHOD.

  METHOD  tms_in_remote_sys.
    DATA lv_system_name TYPE  stpa-sysname.

    DATA lv_rfc_error TYPE string.
    DATA lv_rfc_msg TYPE c LENGTH 200.
    DATA lv_options TYPE c LENGTH 8.
    DATA lv_rc TYPE i.
    DATA lv_detail TYPE string.

    "    lv_system_name = sy-sysid(3).
    lv_system_name = ms_target_sys-target_sys.

    " push cofile + datafile to the target system first
    " (the two trans dirs are NOT shared across the domains)
    set_step( |transfer transport files { is_e070-trkorr } -> { lv_system_name }| ).
    transfer_files( is_e070 = is_e070 ).

    " pack import options: again/originality/repairs/transtype/tabletype/predec
    CONCATENATE ms_scr->imp_again ms_scr->ign_orig ms_scr->ign_repair
                ms_scr->ign_transtype ms_scr->ign_tabletype ms_scr->ign_predec
           INTO lv_options RESPECTING BLANKS.

    set_step( |tp import { is_e070-trkorr } in { lv_system_name } (mode { iv_import_mode }, options { lv_options })| ).

    CALL FUNCTION 'Z_CTS002_TMS_TP_IMPORT'
      DESTINATION ms_target_sys-rfcdest
      EXPORTING
        iv_system_name = lv_system_name
        iv_request     = is_e070-trkorr
        iv_vers_ignore = vers_ign
        iv_options     = lv_options
        iv_import_mode = iv_import_mode
      IMPORTING
        ev_error       = lv_rfc_error
      EXCEPTIONS
        system_failure         = 1 MESSAGE lv_rfc_msg
        communication_failure  = 2 MESSAGE lv_rfc_msg
        OTHERS                 = 3.

    lv_rc = sy-subrc.

    IF lv_rc <> 0 OR lv_rfc_error IS NOT INITIAL.
      lv_detail = lv_rfc_error.
      IF lv_detail IS INITIAL.
        lv_detail = 'no error text from target system - check its STMS import queue / tp log'.
      ENDIF.
      RAISE EXCEPTION TYPE zcx_cts002_data_error
        EXPORTING
          descr = |Import of { is_e070-trkorr } into { lv_system_name } failed (rfc rc={ lv_rc } { lv_rfc_msg }): { lv_detail }|.
    ENDIF.

    rv_result = COND string( WHEN iv_import_mode = 3
                             THEN |files pushed and buffered (import skipped)|
                             ELSE |import to { lv_system_name } finished, target reported no error (verify in STMS)| ).

  ENDMETHOD.

  METHOD transfer_files.
    " Copy the released request's cofile + datafile to the target
    " system via RFC (the trans directories are not shared).
    DATA lv_dir TYPE c LENGTH 60.
    DATA lv_base TYPE c LENGTH 40.
    DATA lv_subdir TYPE c LENGTH 10.
    DATA lv_full TYPE string.
    DATA lt_data TYPE solix_tab.
    DATA ls_x TYPE solix.
    DATA lv_err TYPE string.
    DATA lv_bytes TYPE i.
    DATA lv_msg TYPE c LENGTH 100.
    DATA lv_rfcmsg TYPE c LENGTH 200.
    DATA lv_total TYPE i.
    DATA lv_data TYPE xstring.
    DATA lv_off TYPE i.
    DATA lv_len TYPE i.
    DATA lv_rc TYPE i.
    DATA lv_detail TYPE string.

    CALL 'C_SAPGPARAM' ID 'NAME' FIELD 'DIR_TRANS'
      ID 'VALUE' FIELD lv_dir.

    DO 2 TIMES.
      CASE sy-index.
        WHEN 1.
          lv_subdir = 'cofiles'.
          CONCATENATE 'K' is_e070-trkorr+4(6) '.' sy-sysid
            INTO lv_base.
        WHEN 2.
          lv_subdir = 'data'.
          CONCATENATE 'R' is_e070-trkorr+4(6) '.' sy-sysid
            INTO lv_base.
      ENDCASE.

      CONCATENATE lv_dir lv_subdir lv_base INTO lv_full
        SEPARATED BY '/'.

      CLEAR: lt_data, lv_err, lv_bytes, lv_rfcmsg.

      OPEN DATASET lv_full FOR INPUT IN BINARY MODE
        MESSAGE lv_msg.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |{ lv_subdir }/{ lv_base } cannot be opened on { sy-sysid } ({ lv_dir }): { lv_msg } - is { is_e070-trkorr } really released?|.
      ENDIF.

      " Read the WHOLE file in one call (ZUD pattern). Chunked reads
      " with READ DATASET drop the final partial chunk: at end-of-file
      " sy-subrc returns 4 even when data was read.
      CLEAR: lv_total, lv_data.
      READ DATASET lv_full INTO lv_data.
      lv_rc = sy-subrc.
      CLOSE DATASET lv_full.
      lv_total = xstrlen( lv_data ).

      IF lv_total = 0.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |{ lv_subdir }/{ lv_base } is empty (read rc={ lv_rc }) - nothing to import on the target system|.
      ENDIF.

      CLEAR lv_off.
      WHILE lv_off < lv_total.
        lv_len = lv_total - lv_off.
        IF lv_len > 255.
          lv_len = 255.
        ENDIF.
        CLEAR ls_x.
        ls_x-line = lv_data+lv_off(lv_len).
        APPEND ls_x TO lt_data.
        lv_off = lv_off + lv_len.
      ENDWHILE.

      CALL FUNCTION 'Z_CTS002_FILE_UPLOAD'
        DESTINATION ms_target_sys-rfcdest
        EXPORTING
          iv_filename = lv_base
          iv_subdir   = lv_subdir
          iv_total_len = lv_total
          it_data     = lt_data
        IMPORTING
          ev_error    = lv_err
          ev_bytes    = lv_bytes
        EXCEPTIONS
          system_failure        = 1 MESSAGE lv_rfcmsg
          communication_failure = 2 MESSAGE lv_rfcmsg
          OTHERS                = 3.

      lv_rc = sy-subrc.

      IF lv_rc <> 0 OR lv_err IS NOT INITIAL.
        lv_detail = lv_err.
        IF lv_detail IS INITIAL.
          lv_detail = 'no error text from target system'.
        ENDIF.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |Upload { lv_subdir }/{ lv_base } ({ lv_total } bytes) to { ms_target_sys-target_sys } failed (rfc rc={ lv_rc } { lv_rfcmsg }): { lv_detail }|.
      ENDIF.

      IF lv_bytes IS NOT INITIAL AND lv_bytes <> lv_total.
        RAISE EXCEPTION TYPE zcx_cts002_data_error
          EXPORTING
            descr = |Upload { lv_subdir }/{ lv_base } incomplete: { lv_bytes } of { lv_total } bytes written to { ms_target_sys-target_sys }|.
      ENDIF.

      add_log( iv_msgty = 'S'
               iv_text = |{ lv_subdir }/{ lv_base }: { lv_total } bytes -> { ms_target_sys-target_sys }| ).
    ENDDO.
  ENDMETHOD.

ENDCLASS.
