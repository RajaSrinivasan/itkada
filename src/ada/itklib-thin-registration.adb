with Ada.Unchecked_Conversion;
with Interfaces.C;
with System;

package body Itklib.Thin.Registration with SPARK_Mode => Off is
   use type Interfaces.C.int;
   use type System.Address;

   type Object is null record with Convention => C;
   type Object_Ptr is access all Object with Convention => C, Storage_Size => 0;

   function Address_To_Pointer is new Ada.Unchecked_Conversion
     (System.Address, Object_Ptr);

   type Error_Record is record
      Code : Interfaces.C.int;
      What : Interfaces.C.char_array (1 .. 1024);
      Where : Interfaces.C.char_array (1 .. 256);
   end record
     with Convention => C;

   function To_Pointer (Handle : System.Address) return Object_Ptr is
     (if Handle = System.Null_Address then null else Address_To_Pointer (Handle));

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

   function itklib_translation_register_2d
     (Fixed, Moving : Object_Ptr; Offset_X, Offset_Y : access Interfaces.C.double;
      Error : access Error_Record) return Interfaces.C.int
   with Import, Convention => C, External_Name => "itklib_translation_register_2d";

   procedure Translation_2D
     (Fixed, Moving : System.Address; Offset_X, Offset_Y : out Interfaces.C.double)
   is
      Error : aliased Error_Record;
      X : aliased Interfaces.C.double := 0.0;
      Y : aliased Interfaces.C.double := 0.0;
      Code : Interfaces.C.int;
   begin
      if Fixed = System.Null_Address or else Moving = System.Null_Address then
         raise Itklib.Itk_Error with "null image";
      end if;
      Code :=
        itklib_translation_register_2d
          (To_Pointer (Fixed), To_Pointer (Moving), X'Unchecked_Access, Y'Unchecked_Access,
           Error'Unchecked_Access);
      Check (Code, Error);
      Offset_X := X;
      Offset_Y := Y;
   end Translation_2D;
end Itklib.Thin.Registration;
