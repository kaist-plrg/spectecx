(** The [.spectec] files in [path] form one spec. When [recursive] is true, the
    spec also includes files in nested directories. *)
type spec_directory = { path : string; recursive : bool }

(** A failure while reading a file or listing a directory. *)
type io_error

(** [spec_directory] records the directory the loader searched and whether it
    searched nested directories. [files] lists the spec's files in parser order,
    as defined by {!Spectec.compare_spec_files}. [contents] holds the available
    text for those files in the same order. [io_errors] records failures while
    listing directories or reading files. All paths in [t] are canonical. *)
type t = private {
  spec_directory : spec_directory;
  files : string list;
  contents : Spectec.spec_source list;
  io_errors : io_error list;
}

(** [canonical_path path] is [path] made absolute with symbolic links resolved.
    When [path] cannot be resolved, only its directory is resolved. When neither
    can be resolved, the result is [path] made absolute. *)
val canonical_path : string -> string

(** [spec_directory_of path] resolves [path] with {!canonical_path}. If the
    resolved path names a directory, the marker search starts there. Otherwise,
    it starts in the directory holding the resolved file. The search examines
    the starting directory and its parents for a [*.spec] marker. The result's
    [path] names the nearest directory with a marker, with [recursive = true],
    or the starting directory with [recursive = false] if no marker is found. *)
val spec_directory_of : string -> spec_directory

(** [contains spec_directory ~file] resolves [file] with {!canonical_path} and
    tests whether its directory is [spec_directory.path]. When
    [spec_directory.recursive] is true, directories nested inside
    [spec_directory.path] also match. The file need not exist or have a
    [.spectec] extension. *)
val contains : spec_directory -> file:string -> bool

(** [load ~buffers path] loads the spec containing the file or directory [path].
    A file's text comes from [buffers] when [buffers] holds it, and from disk
    otherwise. The loader also includes [.spectec] files from [buffers] that
    satisfy [contains (spec_directory_of path) ~file], even if they do not exist
    on disk. *)
val load : buffers:Spectec.spec_source list -> string -> t

(** [io_diagnostics sources] returns diagnostics for [sources.io_errors] with
    canonical paths in their locations. Messages for read errors use the file's
    basename. Messages for listing errors name the directory relative to the
    parent of [sources.spec_directory.path]. *)
val io_diagnostics : t -> Spectec.Diagnostic.t list

val equal : t -> t -> bool

(** [find_text_opt contents ~file] is the text of the source in [contents] whose
    filename is exactly [file]. The lookup searches only the supplied
    [contents], which need not include every file in a spec. *)
val find_text_opt : Spectec.spec_source list -> file:string -> string option
