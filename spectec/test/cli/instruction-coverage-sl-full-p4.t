P4 CLI: instruction-coverage full in SL mode against header declarations.

The P4 spec supplies iterated SL instructions for these coverage tests.

  $ cat > two.p4 <<EOF
  > header h_t { bit<8> a; bit<8> b; }
  > EOF
  $ cat > none.p4 <<EOF
  > header h_t { }
  > EOF
  $ spectec p4 typecheck --spec-dir ../../specs/p4 -p two.p4 --color never --sl --instruction-coverage.level full > two.txt 2>/dev/null
  $ spectec p4 typecheck --spec-dir ../../specs/p4 -p none.p4 --color never --sl --instruction-coverage.level full > none.txt 2>/dev/null

The two fields of the header give two repetitions. Coverage counts an attempt and its result for each repetition.

  $ sed -n '/^relation Decl_ok:/,/^relation/p' two.txt | grep -A7 '% <: headerTypeDeclaration:'
     1/####      % <: headerTypeDeclaration:
     1            let annotationList HEADER name typeParameterListOpt { typeFieldList } =...
     1              rel TypeParameterListOpt_ok: BLOCK TC_0 |- typeParameterListOpt : TC_...
     1                let (annotationList_f type_f name_f ';')*{<- annotationList_f*, nam...
     2                  rel (Type_ok: BLOCK TC_1 |- (type_f as typeOrVoid) : typeIR_f '#'...
     2/####               if (typeId'* matches [])*{<- typeId'**}
     1                      let nameIR = $name(name)
     2                        let (nameIR_f = $name(name_f))*{<- name_f* | -> nameIR_f*}
  $ sed -n '/^relation Type_wf:/,/^relation/p' two.txt | grep -A5 '% <: headerTypeIR:'
     1/####      % <: headerTypeIR:
     1            let HEADER _typeId < _typeArgumentIR* > { (_annotationList typeIR_field...
     1/####         if $distinct_<nameIR>(nameIR_field*)
     2/####           if $nestable_header(typeIR_field)*{<- typeIR_field*}
     2/####             relassert (Type_wf: B |- typeIR_field)*{<- typeIR_field*}
     1                    holds

An empty header gives zero repetitions. Coverage leaves the iterated instruction uncovered even though execution proceeds to the following instructions.

  $ sed -n '/^relation Decl_ok:/,/^relation/p' none.txt | grep -A7 '% <: headerTypeDeclaration:'
     1/####      % <: headerTypeDeclaration:
     1            let annotationList HEADER name typeParameterListOpt { typeFieldList } =...
     1              rel TypeParameterListOpt_ok: BLOCK TC_0 |- typeParameterListOpt : TC_...
     1                let (annotationList_f type_f name_f ';')*{<- annotationList_f*, nam...
  ####                  rel (Type_ok: BLOCK TC_1 |- (type_f as typeOrVoid) : typeIR_f '#'...
  ####/####               if (typeId'* matches [])*{<- typeId'**}
     1                      let nameIR = $name(name)
  ####                        let (nameIR_f = $name(name_f))*{<- name_f* | -> nameIR_f*}
  $ sed -n '/^relation Type_wf:/,/^relation/p' none.txt | grep -A5 '% <: headerTypeIR:'
     1/####      % <: headerTypeIR:
     1            let HEADER _typeId < _typeArgumentIR* > { (_annotationList typeIR_field...
     1/####         if $distinct_<nameIR>(nameIR_field*)
  ####/####           if $nestable_header(typeIR_field)*{<- typeIR_field*}
  ####/####             relassert (Type_wf: B |- typeIR_field)*{<- typeIR_field*}
     1                    holds
