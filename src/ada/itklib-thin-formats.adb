with Ada.Unchecked_Conversion;
with Interfaces.C;
with Interfaces.C.Strings;
with System;

package body Itklib.Thin.Formats with SPARK_Mode => Off is
   use type Interfaces.C.int;
   use type System.Address;

   type Object is null record with Convention => C;
   type Object_Ptr is access all Object with Convention => C, Storage_Size => 0;

   function Address_To_Pointer is new Ada.Unchecked_Conversion
     (System.Address, Object_Ptr);
   function Pointer_To_Address is new Ada.Unchecked_Conversion
     (Object_Ptr, System.Address);

   type Error_Record is record
      Code : Interfaces.C.int;
      What : Interfaces.C.char_array (1 .. 1024);
      Where : Interfaces.C.char_array (1 .. 256);
   end record
     with Convention => C;

   function To_Pointer (Handle : System.Address) return Object_Ptr is
     (if Handle = System.Null_Address then null else Address_To_Pointer (Handle));

   function To_Handle (Pointer : Object_Ptr) return System.Address is
     (if Pointer = null then System.Null_Address else Pointer_To_Address (Pointer));

   function Pixel_Id (Kind : Itklib.Pixel_Kind) return Interfaces.C.int is
   begin
      case Kind is
         when Itklib.UInt8 =>
            return 1;
         when Itklib.Int8 =>
            return 2;
         when Itklib.UInt16 =>
            return 3;
         when Itklib.Int16 =>
            return 4;
         when Itklib.UInt32 =>
            return 5;
         when Itklib.Int32 =>
            return 6;
         when Itklib.UInt64 =>
            return 7;
         when Itklib.Int64 =>
            return 8;
         when Itklib.Float32 =>
            return 9;
         when Itklib.Float64 =>
            return 10;
      end case;
   end Pixel_Id;

   function Kind_Of (Code : Interfaces.C.int) return Itklib.Pixel_Kind is
   begin
      case Code is
         when 1 =>
            return Itklib.UInt8;
         when 2 =>
            return Itklib.Int8;
         when 3 =>
            return Itklib.UInt16;
         when 4 =>
            return Itklib.Int16;
         when 5 =>
            return Itklib.UInt32;
         when 6 =>
            return Itklib.Int32;
         when 7 =>
            return Itklib.UInt64;
         when 8 =>
            return Itklib.Int64;
         when 9 =>
            return Itklib.Float32;
         when 10 =>
            return Itklib.Float64;
         when others =>
            return Itklib.UInt16;
      end case;
   end Kind_Of;

   function Message (Error : Error_Record) return String is
      What : constant String := Interfaces.C.To_Ada (Error.What, Trim_Nul => True);
      Where : constant String := Interfaces.C.To_Ada (Error.Where, Trim_Nul => True);
   begin
      if Where'Length = 0 then
         return What;
      end if;
      return What & " (" & Where & ")";
   end Message;

   procedure Check (Code : Interfaces.C.int; Error : Error_Record) is
   begin
      case Code is
         when 0 =>
            null;
         when 2 =>
            raise Itklib.Unsupported_Instantiation with Message (Error);
         when 3 =>
            raise Storage_Error with Message (Error);
         when others =>
            raise Itklib.Itk_Error with Message (Error);
      end case;
   end Check;

   function itklib_factory_reader_new
     (Pixel : Interfaces.C.int; Dimension : Interfaces.C.unsigned;
      Out_Object : access Object_Ptr; Error : access Error_Record) return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_factory_reader_new";

   function itklib_factory_writer_new
     (Pixel : Interfaces.C.int; Dimension : Interfaces.C.unsigned;
      Out_Object : access Object_Ptr; Error : access Error_Record) return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_factory_writer_new";

   function itklib_dicom_series_new
     (Pixel : Interfaces.C.int; Out_Object : access Object_Ptr; Error : access Error_Record)
      return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_dicom_series_new";

   function itklib_dicom_series_set_directory
     (Reader : Object_Ptr; Path : Interfaces.C.Strings.chars_ptr; Error : access Error_Record)
      return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_dicom_series_set_directory";

   function itklib_slice_new
     (Pixel : Interfaces.C.int; Out_Object : access Object_Ptr; Error : access Error_Record)
      return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_slice_new";

   function itklib_slice_set
     (Filter : Object_Ptr; Axis : Interfaces.C.unsigned; Index : Interfaces.Integer_64;
      Error : access Error_Record) return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_slice_set";

   function itklib_probe_image
     (Path : Interfaces.C.Strings.chars_ptr; Dimension : access Interfaces.C.unsigned;
      Size : access Interfaces.Unsigned_64; Spacing, Origin, Direction : access Interfaces.C.double;
      Pixel_Id, Components : access Interfaces.C.int; Error : access Error_Record)
      return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_probe_image";

   function itklib_probe_dicom_series
     (Path : Interfaces.C.Strings.chars_ptr; Dimension : access Interfaces.C.unsigned;
      Size : access Interfaces.Unsigned_64; Spacing, Origin, Direction : access Interfaces.C.double;
      Pixel_Id, Components : access Interfaces.C.int; Slices : access Interfaces.C.unsigned;
      Error : access Error_Record) return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_probe_dicom_series";

   function Make (Kind : Itklib.Pixel_Kind; Dimension : Positive; Writer : Boolean)
     return System.Address
   is
      Out_Object : aliased Object_Ptr := null;
      Error : aliased Error_Record;
      Code : Interfaces.C.int;
   begin
      if Writer then
         Code :=
           itklib_factory_writer_new
             (Pixel_Id (Kind), Interfaces.C.unsigned (Dimension),
              Out_Object'Unchecked_Access, Error'Unchecked_Access);
      else
         Code :=
           itklib_factory_reader_new
             (Pixel_Id (Kind), Interfaces.C.unsigned (Dimension),
              Out_Object'Unchecked_Access, Error'Unchecked_Access);
      end if;
      Check (Code, Error);
      return To_Handle (Out_Object);
   end Make;

   function Factory_Reader_New
     (Kind : Itklib.Pixel_Kind; Dimension : Positive) return System.Address is
     (Make (Kind, Dimension, False));

   function Factory_Writer_New
     (Kind : Itklib.Pixel_Kind; Dimension : Positive) return System.Address is
     (Make (Kind, Dimension, True));

   function Dicom_Series_New (Kind : Itklib.Pixel_Kind) return System.Address is
      Out_Object : aliased Object_Ptr := null;
      Error : aliased Error_Record;
      Code : Interfaces.C.int;
   begin
      Code :=
        itklib_dicom_series_new
          (Pixel_Id (Kind), Out_Object'Unchecked_Access, Error'Unchecked_Access);
      Check (Code, Error);
      return To_Handle (Out_Object);
   end Dicom_Series_New;

   procedure Dicom_Series_Set_Directory (Handle : System.Address; Path : String) is
      use Interfaces.C.Strings;
      C_Path : chars_ptr := New_String (Path);
      Error : aliased Error_Record;
      Code : Interfaces.C.int;
   begin
      if Handle = System.Null_Address then
         Free (C_Path);
         raise Itklib.Itk_Error with "null ITK handle";
      end if;
      Code :=
        itklib_dicom_series_set_directory
          (To_Pointer (Handle), C_Path, Error'Unchecked_Access);
      Free (C_Path);
      Check (Code, Error);
   end Dicom_Series_Set_Directory;

   function Slice_New (Kind : Itklib.Pixel_Kind) return System.Address is
      Out_Object : aliased Object_Ptr := null;
      Error : aliased Error_Record;
      Code : Interfaces.C.int;
   begin
      Code := itklib_slice_new (Pixel_Id (Kind), Out_Object'Unchecked_Access, Error'Unchecked_Access);
      Check (Code, Error);
      return To_Handle (Out_Object);
   end Slice_New;

   procedure Slice_Set
     (Handle : System.Address; Axis : Positive; Index : Interfaces.Integer_64)
   is
      Error : aliased Error_Record;
      Code : Interfaces.C.int;
   begin
      if Handle = System.Null_Address then
         raise Itklib.Itk_Error with "null ITK handle";
      end if;
      if Axis not in 1 .. 3 then
         raise Itklib.Itk_Error with "slice axis must be 1, 2, or 3";
      end if;
      Code :=
        itklib_slice_set
          (To_Pointer (Handle), Interfaces.C.unsigned (Axis - 1), Index, Error'Unchecked_Access);
      Check (Code, Error);
   end Slice_Set;

   function Read_Probe
     (Path : String; Series : Boolean) return Probe
   is
      use Interfaces.C.Strings;
      type C_U64 is array (0 .. 3) of aliased Interfaces.Unsigned_64 with Convention => C;
      type C_F64_4 is array (0 .. 3) of aliased Interfaces.C.double with Convention => C;
      type C_F64_16 is array (0 .. 15) of aliased Interfaces.C.double with Convention => C;
      C_Path : chars_ptr := New_String (Path);
      Error : aliased Error_Record;
      Dimension : aliased Interfaces.C.unsigned := 0;
      Slices : aliased Interfaces.C.unsigned := 0;
      Pixel_Code : aliased Interfaces.C.int := 0;
      Component_Count : aliased Interfaces.C.int := 0;
      Size : aliased C_U64 := [others => 0];
      Spacing : aliased C_F64_4 := [others => 0.0];
      Origin : aliased C_F64_4 := [others => 0.0];
      Direction : aliased C_F64_16 := [others => 0.0];
      Code : Interfaces.C.int;
      Result : Probe;
   begin
      if Series then
         Code :=
           itklib_probe_dicom_series
             (C_Path, Dimension'Unchecked_Access, Size (0)'Unchecked_Access,
              Spacing (0)'Unchecked_Access, Origin (0)'Unchecked_Access,
              Direction (0)'Unchecked_Access, Pixel_Code'Unchecked_Access,
              Component_Count'Unchecked_Access, Slices'Unchecked_Access,
              Error'Unchecked_Access);
      else
         Code :=
           itklib_probe_image
             (C_Path, Dimension'Unchecked_Access, Size (0)'Unchecked_Access,
              Spacing (0)'Unchecked_Access, Origin (0)'Unchecked_Access,
              Direction (0)'Unchecked_Access, Pixel_Code'Unchecked_Access,
              Component_Count'Unchecked_Access, Error'Unchecked_Access);
      end if;
      Free (C_Path);
      Check (Code, Error);
      Result.Dimension := Natural (Dimension);
      Result.Components := Natural (Component_Count);
      Result.Known_Pixel := Pixel_Code in 1 .. 10;
      if Result.Known_Pixel then
         Result.Pixel := Kind_Of (Pixel_Code);
      end if;
      for Index in 0 .. 3 loop
         Result.Size (Index + 1) := Size (Index);
         Result.Spacing (Index + 1) := Spacing (Index);
         Result.Origin (Index + 1) := Origin (Index);
      end loop;
      for Index in 0 .. 15 loop
         Result.Direction (Index + 1) := Direction (Index);
      end loop;
      Result.Slices := Natural (Slices);
      return Result;
   end Read_Probe;

   function Probe_Image (Path : String) return Probe is (Read_Probe (Path, False));

   function Probe_Dicom_Series (Path : String) return Probe is (Read_Probe (Path, True));
end Itklib.Thin.Formats;
