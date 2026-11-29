with Ada.Command_Line;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Long_Float_Text_IO;
with Ada.Text_IO;
with Adaimg_Command;
with Interfaces;
with Itklib.Filters.Image_Gradient.Gradient_Magnitude;
with Itklib.Filters.Image_Grid.Extract;
with Itklib.Filters.Image_Grid.Slice;
with Itklib.Filters.Image_Intensity.Cast;
with Itklib.Filters.Morphology.Grayscale_Dilate;
with Itklib.Filters.Morphology.Grayscale_Erode;
with Itklib.Filters.Region_Growing.Connected_Threshold;
with Itklib.Filters.Thresholding.Otsu_Threshold;
with Itklib.Filters.Image_Grid.Flip;
with Itklib.Filters.Image_Grid.Resample;
with Itklib.Filters.Image_Grid.Shrink;
with Itklib.Filters.Image_Intensity.Rescale_Intensity;
with Itklib.Filters.Image_Statistics.Statistics;
with Itklib.Filters.Smoothing.Discrete_Gaussian;
with Itklib.Filters.Smoothing.Median;
with Itklib.Filters.Thresholding.Binary_Threshold;
with Itklib.IO.DICOM.Series_Reader;
with Itklib.IO.Image_File_Reader;
with Itklib.IO.Image_File_Writer;
with Itklib.IO.Volume_Reader;
with Itklib.IO.Volume_Writer;
with Itklib.Images;
with Itklib.Pixels.Int16;
with Itklib.Pixels.UInt16;
with Itklib.Thin.Formats;

procedure Adaimg is
   --  Phase 1 CLI. Options only connect a lazy pipeline. The writer's
   --  Update runs it. Filter variables can leave scope: Get_Output anchors
   --  the producer, and Set_Input retains the upstream source.

   package Img is new Itklib.Images (Itklib.Pixels.UInt16, 2);
   package Reader is new Itklib.IO.Image_File_Reader (Img);
   package Writer is new Itklib.IO.Image_File_Writer (Img);
   package Blur is new Itklib.Filters.Smoothing.Discrete_Gaussian (Img, Img);
   package Median is new Itklib.Filters.Smoothing.Median (Img, Img);
   package Thresh is new Itklib.Filters.Thresholding.Binary_Threshold (Img, Img);
   package Rescale is new Itklib.Filters.Image_Intensity.Rescale_Intensity (Img, Img);
   package Shrink is new Itklib.Filters.Image_Grid.Shrink (Img, Img);
   package Resample is new Itklib.Filters.Image_Grid.Resample (Img, Img);
   package Flip is new Itklib.Filters.Image_Grid.Flip (Img);
   package Crop is new Itklib.Filters.Image_Grid.Extract (Img, Img);
   package Edge is new Itklib.Filters.Image_Gradient.Gradient_Magnitude (Img, Img);
   package Erode is new Itklib.Filters.Morphology.Grayscale_Erode (Img, Img);
   package Dilate is new Itklib.Filters.Morphology.Grayscale_Dilate (Img, Img);
   package Otsu is new Itklib.Filters.Thresholding.Otsu_Threshold (Img, Img);
   package Grow is new Itklib.Filters.Region_Growing.Connected_Threshold (Img, Img);
   package U16_3 is new Itklib.Images (Itklib.Pixels.UInt16, 3);
   package I16_2 is new Itklib.Images (Itklib.Pixels.Int16, 2);
   package I16_3 is new Itklib.Images (Itklib.Pixels.Int16, 3);
   package Read_U16_2 is new Itklib.IO.Volume_Reader (Img);
   package Read_U16_3 is new Itklib.IO.Volume_Reader (U16_3);
   package Read_I16_2 is new Itklib.IO.Volume_Reader (I16_2);
   package Read_I16_3 is new Itklib.IO.Volume_Reader (I16_3);
   package Write_U16_2 is new Itklib.IO.Volume_Writer (Img);
   package Write_U16_3 is new Itklib.IO.Volume_Writer (U16_3);
   package Write_I16_2 is new Itklib.IO.Volume_Writer (I16_2);
   package Write_I16_3 is new Itklib.IO.Volume_Writer (I16_3);
   package Series_I16 is new Itklib.IO.DICOM.Series_Reader (I16_3);
   package Series_U16 is new Itklib.IO.DICOM.Series_Reader (U16_3);
   package Slice_U16 is new Itklib.Filters.Image_Grid.Slice (U16_3, Img);
   package Slice_I16 is new Itklib.Filters.Image_Grid.Slice (I16_3, I16_2);
   package Cast_I16 is new Itklib.Filters.Image_Intensity.Cast (I16_2, Img);
   use type Ada.Directories.File_Kind;
   use type Itklib.Pixel_Kind;
   use type Adaimg_Command.Op_Kind;

   function Apply
     (Op : Adaimg_Command.Operation; Current : Img.Image) return Img.Image
   is
   begin
      case Op.Kind is
         when Adaimg_Command.Blur =>
            declare
               F : Blur.Filter := Blur.Create;
               Sigma_2 : constant Long_Float := Op.Sigma * Op.Sigma;
            begin
               F.Set_Input (Current);
               F.Set_Variance ((Sigma_2, Sigma_2));
               return F.Get_Output;
            end;
         when Adaimg_Command.Median =>
            declare
               F : Median.Filter := Median.Create;
            begin
               F.Set_Input (Current);
               F.Set_Radius ((Op.Radius, Op.Radius));
               return F.Get_Output;
            end;
         when Adaimg_Command.Threshold =>
            declare
               F : Thresh.Filter := Thresh.Create;
            begin
               F.Set_Input (Current);
               F.Set_Lower_Threshold (Op.Low);
               F.Set_Upper_Threshold (Op.High);
               F.Set_Inside_Value (65_535.0);
               F.Set_Outside_Value (0.0);
               return F.Get_Output;
            end;
         when Adaimg_Command.Rescale =>
            declare
               F : Rescale.Filter := Rescale.Create;
            begin
               F.Set_Input (Current);
               F.Set_Output_Minimum (Op.Low);
               F.Set_Output_Maximum (Op.High);
               return F.Get_Output;
            end;
         when Adaimg_Command.Resize_Shrink =>
            declare
               F : Shrink.Filter := Shrink.Create;
            begin
               F.Set_Input (Current);
               F.Set_Shrink_Factors ((Op.Shrink_Factor, Op.Shrink_Factor));
               return F.Get_Output;
            end;
         when Adaimg_Command.Resize_Resample =>
            declare
               F : Resample.Filter := Resample.Create;
            begin
               --  The input size is not known until Update. The filter
               --  applies the scale in GenerateOutputInformation.
               F.Set_Input (Current);
               F.Set_Uniform_Scale (Op.Scale);
               return F.Get_Output;
            end;
         when Adaimg_Command.Resize_Copy =>
            return Current;
         when Adaimg_Command.Flip =>
            declare
               F : Flip.Filter := Flip.Create;
               Axes : Flip.Axis_Flags := (others => False);
            begin
               Axes (Op.Flip_Axis) := True;
               F.Set_Input (Current);
               F.Set_Flip_Axes (Axes);
               return F.Get_Output;
            end;
         when Adaimg_Command.Crop =>
            declare
               F : Crop.Filter := Crop.Create;
               Region : constant Img.Region :=
                 (Start =>
                    (Interfaces.Integer_64 (Op.Crop_X),
                     Interfaces.Integer_64 (Op.Crop_Y)),
                  Extent =>
                    (Interfaces.Unsigned_64 (Op.Crop_W),
                     Interfaces.Unsigned_64 (Op.Crop_H)));
            begin
               F.Set_Input (Current);
               F.Set_Extraction_Region (Region);
               return F.Get_Output;
            end;
         when Adaimg_Command.Edge =>
            declare
               F : Edge.Filter := Edge.Create;
            begin
               F.Set_Input (Current);
               return F.Get_Output;
            end;
         when Adaimg_Command.Erode =>
            declare
               F : Erode.Filter := Erode.Create;
            begin
               F.Set_Input (Current);
               F.Set_Radius ((Op.Radius, Op.Radius));
               return F.Get_Output;
            end;
         when Adaimg_Command.Dilate =>
            declare
               F : Dilate.Filter := Dilate.Create;
            begin
               F.Set_Input (Current);
               F.Set_Radius ((Op.Radius, Op.Radius));
               return F.Get_Output;
            end;
         when Adaimg_Command.Otsu =>
            declare
               F : Otsu.Filter := Otsu.Create;
            begin
               F.Set_Input (Current);
               F.Set_Inside_Value (65_535.0);
               F.Set_Outside_Value (0.0);
               return F.Get_Output;
            end;
         when Adaimg_Command.Grow =>
            declare
               F : Grow.Filter := Grow.Create;
               Seed : constant Img.Index :=
                 (Interfaces.Integer_64 (Op.Seed_X),
                  Interfaces.Integer_64 (Op.Seed_Y));
            begin
               F.Set_Input (Current);
               F.Set_Lower (Op.Low);
               F.Set_Upper (Op.High);
               F.Set_Replace_Value (65_535.0);
               F.Set_Seed (Seed);
               return F.Get_Output;
            end;
         when Adaimg_Command.Canny =>
            raise Itklib.Itk_Error with
              "Canny needs float32. Run tools/add_pixel_type.py --pixel float32 --dims 2,3 and rebuild.";
         when Adaimg_Command.Slice =>
            raise Itklib.Itk_Error with
              "-slice reads a 3D NIfTI, MetaImage, NRRD, or DICOM series";
      end case;
   end Apply;

   procedure Put_Mean (Value : Long_Float) is
   begin
      Ada.Long_Float_Text_IO.Put (Value, Fore => 1, Aft => 4, Exp => 0);
   end Put_Mean;

   function Plain (Value : Interfaces.Unsigned_64) return String is
      Text : constant String := Interfaces.Unsigned_64'Image (Value);
   begin
      if Text'Length > 0 and then Text (Text'First) = ' ' then
         return Text (Text'First + 1 .. Text'Last);
      end if;
      return Text;
   end Plain;

   package Stats_Filter is new Itklib.Filters.Image_Statistics.Statistics (Img);

   procedure Run_Identify (Path : String) is
      Input : Reader.Filter := Reader.Create;
      Stats : Stats_Filter.Filter := Stats_Filter.Create;
   begin
      Input.Set_File_Name (Path);
      Stats.Set_Input (Input.Get_Output);
      Stats.Update;
      declare
         Image : constant Img.Image := Input.Get_Output;
         Region : constant Img.Region := Img.Largest_Possible_Region (Image);
         Space : constant Img.Vector := Image.Spacing;
      begin
         Ada.Text_IO.Put (Path);
         Ada.Text_IO.Put (" PNG 2D ");
         Ada.Text_IO.Put (Plain (Region.Extent (1)));
         Ada.Text_IO.Put ("x");
         Ada.Text_IO.Put (Plain (Region.Extent (2)));
         Ada.Text_IO.Put (" UInt16 spacing ");
         Ada.Long_Float_Text_IO.Put (Space (1), Fore => 1, Aft => 6, Exp => 0);
         Ada.Text_IO.Put ("x");
         Ada.Long_Float_Text_IO.Put (Space (2), Fore => 1, Aft => 6, Exp => 0);
         Ada.Text_IO.Put (" min");
         Ada.Text_IO.Put (Long_Integer'Image (Long_Integer (Stats.Minimum)));
         Ada.Text_IO.Put (" max");
         Ada.Text_IO.Put (Long_Integer'Image (Long_Integer (Stats.Maximum)));
         Ada.Text_IO.Put (" mean ");
         Put_Mean (Stats.Mean);
         Ada.Text_IO.New_Line;
      end;
   end Run_Identify;

   function Suffix_Is (Path, Suffix : String) return Boolean is
     (Path'Length >= Suffix'Length
      and then Path (Path'Last - Suffix'Length + 1 .. Path'Last) = Suffix);

   function Volume_Name (Path : String) return String is
   begin
      if Suffix_Is (Path, ".nii.gz") or else Suffix_Is (Path, ".nii") then
         return "NIfTI";
      elsif Suffix_Is (Path, ".nrrd") or else Suffix_Is (Path, ".nhdr") then
         return "NRRD";
      elsif Suffix_Is (Path, ".mha") or else Suffix_Is (Path, ".mhd") then
         return "MetaImage";
      else
         return "";
      end if;
   end Volume_Name;

   function Is_Directory (Path : String) return Boolean is
     (Ada.Directories.Exists (Path)
      and then Ada.Directories.Kind (Path) = Ada.Directories.Directory);

   procedure Put_Spacing (Value : Itklib.Thin.Double_Array) is
   begin
      for Index in Value'Range loop
         if Index > Value'First then
            Ada.Text_IO.Put ("x");
         end if;
         Ada.Long_Float_Text_IO.Put (Long_Float (Value (Index)), Fore => 1, Aft => 6, Exp => 0);
      end loop;
   end Put_Spacing;

   procedure Put_Extent (Extent : Itklib.Thin.Extent_Array) is
   begin
      for Index in Extent'Range loop
         if Index > Extent'First then
            Ada.Text_IO.Put ("x");
         end if;
         Ada.Text_IO.Put (Plain (Extent (Index)));
      end loop;
   end Put_Extent;

   function Pixel_Name (Kind : Itklib.Pixel_Kind) return String is
   begin
      case Kind is
         when Itklib.UInt16 =>
            return "UInt16";
         when Itklib.Int16 =>
            return "Int16";
         when others =>
            return Itklib.Pixel_Kind'Image (Kind);
      end case;
   end Pixel_Name;

   procedure Accumulate
     (Value : Long_Float; Count : in out Natural; Total, Least, Greatest : in out Long_Float)
   is
   begin
      if Count = 0 or else Value < Least then
         Least := Value;
      end if;
      if Count = 0 or else Value > Greatest then
         Greatest := Value;
      end if;
      Total := Total + Value;
      Count := Count + 1;
   end Accumulate;

   procedure Finish
     (Count : Natural; Total, Least, Greatest : Long_Float; Low, High, Mean : out Long_Float)
   is
   begin
      Low := Least;
      High := Greatest;
      if Count = 0 then
         Mean := 0.0;
      else
         Mean := Total / Long_Float (Count);
      end if;
   end Finish;

   procedure Sum_U16_2 (Image : in out Img.Image; Low, High, Mean : out Long_Float) is
      Count : Natural := 0;
      Total, Least, Greatest : Long_Float := 0.0;
      procedure Read (Data : in out Img.Pixel_Array) is
      begin
         for Item of Data loop
            Accumulate (Long_Float (Item), Count, Total, Least, Greatest);
         end loop;
      end Read;
      procedure Apply is new Img.With_Buffer (Read);
   begin
      Apply (Image);
      Finish (Count, Total, Least, Greatest, Low, High, Mean);
   end Sum_U16_2;

   procedure Sum_U16_3 (Image : in out U16_3.Image; Low, High, Mean : out Long_Float) is
      Count : Natural := 0;
      Total, Least, Greatest : Long_Float := 0.0;
      procedure Read (Data : in out U16_3.Pixel_Array) is
      begin
         for Item of Data loop
            Accumulate (Long_Float (Item), Count, Total, Least, Greatest);
         end loop;
      end Read;
      procedure Apply is new U16_3.With_Buffer (Read);
   begin
      Apply (Image);
      Finish (Count, Total, Least, Greatest, Low, High, Mean);
   end Sum_U16_3;

   procedure Sum_I16_2 (Image : in out I16_2.Image; Low, High, Mean : out Long_Float) is
      Count : Natural := 0;
      Total, Least, Greatest : Long_Float := 0.0;
      procedure Read (Data : in out I16_2.Pixel_Array) is
      begin
         for Item of Data loop
            Accumulate (Long_Float (Item), Count, Total, Least, Greatest);
         end loop;
      end Read;
      procedure Apply is new I16_2.With_Buffer (Read);
   begin
      Apply (Image);
      Finish (Count, Total, Least, Greatest, Low, High, Mean);
   end Sum_I16_2;

   procedure Sum_I16_3 (Image : in out I16_3.Image; Low, High, Mean : out Long_Float) is
      Count : Natural := 0;
      Total, Least, Greatest : Long_Float := 0.0;
      procedure Read (Data : in out I16_3.Pixel_Array) is
      begin
         for Item of Data loop
            Accumulate (Long_Float (Item), Count, Total, Least, Greatest);
         end loop;
      end Read;
      procedure Apply is new I16_3.With_Buffer (Read);
   begin
      Apply (Image);
      Finish (Count, Total, Least, Greatest, Low, High, Mean);
   end Sum_I16_3;

   procedure Report
     (Path, Format_Name : String; Dimension : Positive; Extent : Itklib.Thin.Extent_Array;
      Space : Itklib.Thin.Double_Array; Kind : Itklib.Pixel_Kind; Low, High, Mean : Long_Float)
   is
   begin
      Ada.Text_IO.Put (Path);
      Ada.Text_IO.Put (" " & Format_Name & " ");
      Ada.Text_IO.Put (Positive'Image (Dimension) (2 .. Positive'Image (Dimension)'Last));
      Ada.Text_IO.Put ("D ");
      Put_Extent (Extent (1 .. Dimension));
      Ada.Text_IO.Put (" " & Pixel_Name (Kind) & " spacing ");
      Put_Spacing (Space (1 .. Dimension));
      Ada.Text_IO.Put (" min");
      Ada.Text_IO.Put (Long_Integer'Image (Long_Integer (Low)));
      Ada.Text_IO.Put (" max");
      Ada.Text_IO.Put (Long_Integer'Image (Long_Integer (High)));
      Ada.Text_IO.Put (" mean ");
      Put_Mean (Mean);
      Ada.Text_IO.New_Line;
   end Report;

   procedure Identify_Volume (Path : String) is
      Info : constant Itklib.Thin.Formats.Probe :=
        (if Is_Directory (Path) then Itklib.Thin.Formats.Probe_Dicom_Series (Path)
         else Itklib.Thin.Formats.Probe_Image (Path));
   begin
      if not Info.Known_Pixel or else Info.Pixel not in Itklib.UInt16 | Itklib.Int16
        or else Info.Dimension not in 2 | 3
      then
         raise Itklib.Itk_Error with
           "identify supports 2D and 3D UInt16 and Int16 volumes";
      end if;
      if Is_Directory (Path) then
         if Info.Pixel = Itklib.Int16 then
            declare
               Input : Series_I16.Filter := Series_I16.Create;
               Image : I16_3.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_Directory (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_I16_3 (Image, Low, High, Mean);
               Report (Path, "DICOM", 3, Info.Size, Info.Spacing, Itklib.Int16, Low, High, Mean);
            end;
         else
            declare
               Input : Series_U16.Filter := Series_U16.Create;
               Image : U16_3.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_Directory (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_U16_3 (Image, Low, High, Mean);
               Report (Path, "DICOM", 3, Info.Size, Info.Spacing, Itklib.UInt16, Low, High, Mean);
            end;
         end if;
         return;
      end if;
      declare
         Format_Name : constant String := Volume_Name (Path);
      begin
         if Info.Pixel = Itklib.UInt16 and then Info.Dimension = 2 then
            declare
               Input : Read_U16_2.Filter := Read_U16_2.Create;
               Image : Img.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_File_Name (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_U16_2 (Image, Low, High, Mean);
               Report (Path, Format_Name, 2, Info.Size, Info.Spacing, Itklib.UInt16, Low, High, Mean);
            end;
         elsif Info.Pixel = Itklib.UInt16 then
            declare
               Input : Read_U16_3.Filter := Read_U16_3.Create;
               Image : U16_3.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_File_Name (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_U16_3 (Image, Low, High, Mean);
               Report (Path, Format_Name, 3, Info.Size, Info.Spacing, Itklib.UInt16, Low, High, Mean);
            end;
         elsif Info.Dimension = 2 then
            declare
               Input : Read_I16_2.Filter := Read_I16_2.Create;
               Image : I16_2.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_File_Name (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_I16_2 (Image, Low, High, Mean);
               Report (Path, Format_Name, 2, Info.Size, Info.Spacing, Itklib.Int16, Low, High, Mean);
            end;
         else
            declare
               Input : Read_I16_3.Filter := Read_I16_3.Create;
               Image : I16_3.Image;
               Low, High, Mean : Long_Float;
            begin
               Input.Set_File_Name (Path);
               Input.Update;
               Image := Input.Get_Output;
               Sum_I16_3 (Image, Low, High, Mean);
               Report (Path, Format_Name, 3, Info.Size, Info.Spacing, Itklib.Int16, Low, High, Mean);
            end;
         end if;
      end;
   end Identify_Volume;

   procedure Convert_Volume (Command : Adaimg_Command.Command) is
      Input_Path : constant String := Adaimg_Command.Texts.To_String (Command.Input);
      Output_Path : constant String := Adaimg_Command.Texts.To_String (Command.Output);
      Info : constant Itklib.Thin.Formats.Probe :=
        (if Is_Directory (Input_Path) then Itklib.Thin.Formats.Probe_Dicom_Series (Input_Path)
         else Itklib.Thin.Formats.Probe_Image (Input_Path));
      Slice_At : Integer := -1;
   begin
      for Index in 1 .. Command.Count loop
         if Command.Ops (Index).Kind = Adaimg_Command.Slice then
            if Slice_At >= 0 then
               raise Itklib.Itk_Error with "only one -slice is supported";
            end if;
            Slice_At := Integer (Command.Ops (Index).Slice_Index);
         else
            raise Itklib.Itk_Error with
              "3D volumes accept -slice or a straight format conversion";
         end if;
      end loop;
      if not Info.Known_Pixel or else Info.Pixel not in Itklib.UInt16 | Itklib.Int16
        or else Info.Dimension not in 2 | 3
      then
         raise Itklib.Itk_Error with "volume IO supports 2D and 3D UInt16 and Int16";
      end if;
      if Slice_At >= 0 then
         if Info.Dimension /= 3 then
            raise Itklib.Itk_Error with "-slice needs a 3D volume";
         end if;
         if Info.Pixel = Itklib.UInt16 then
            declare
               Cutter : Slice_U16.Filter := Slice_U16.Create;
               Output : Writer.Filter := Writer.Create;
            begin
               if Is_Directory (Input_Path) then
                  declare
                     Input : Series_U16.Filter := Series_U16.Create;
                  begin
                     Input.Set_Directory (Input_Path);
                     Cutter.Set_Input (Input.Get_Output);
                  end;
               else
                  declare
                     Input : Read_U16_3.Filter := Read_U16_3.Create;
                  begin
                     Input.Set_File_Name (Input_Path);
                     Cutter.Set_Input (Input.Get_Output);
                  end;
               end if;
               Cutter.Set_Slice (3, Interfaces.Integer_64 (Slice_At));
               Output.Set_Input (Cutter.Get_Output);
               Output.Set_File_Name (Output_Path);
               Output.Update;
            end;
         else
            declare
               Cutter : Slice_I16.Filter := Slice_I16.Create;
               As_U16 : Cast_I16.Filter := Cast_I16.Create;
               Output : Writer.Filter := Writer.Create;
            begin
               if Is_Directory (Input_Path) then
                  declare
                     Input : Series_I16.Filter := Series_I16.Create;
                  begin
                     Input.Set_Directory (Input_Path);
                     Cutter.Set_Input (Input.Get_Output);
                     Cutter.Set_Slice (3, Interfaces.Integer_64 (Slice_At));
                     As_U16.Set_Input (Cutter.Get_Output);
                     Output.Set_Input (As_U16.Get_Output);
                     Output.Set_File_Name (Output_Path);
                     Output.Update;
                  end;
               else
                  declare
                     Input : Read_I16_3.Filter := Read_I16_3.Create;
                  begin
                     Input.Set_File_Name (Input_Path);
                     Cutter.Set_Input (Input.Get_Output);
                     Cutter.Set_Slice (3, Interfaces.Integer_64 (Slice_At));
                     As_U16.Set_Input (Cutter.Get_Output);
                     Output.Set_Input (As_U16.Get_Output);
                     Output.Set_File_Name (Output_Path);
                     Output.Update;
                  end;
               end if;
            end;
         end if;
         return;
      end if;
      if Info.Pixel = Itklib.UInt16 and then Info.Dimension = 3 then
         declare
            Output : Write_U16_3.Filter := Write_U16_3.Create;
         begin
            if Is_Directory (Input_Path) then
               declare
                  Input : Series_U16.Filter := Series_U16.Create;
               begin
                  Input.Set_Directory (Input_Path);
                  Output.Set_Input (Input.Get_Output);
               end;
            else
               declare
                  Input : Read_U16_3.Filter := Read_U16_3.Create;
               begin
                  Input.Set_File_Name (Input_Path);
                  Output.Set_Input (Input.Get_Output);
               end;
            end if;
            Output.Set_File_Name (Output_Path);
            Output.Update;
         end;
      elsif Info.Pixel = Itklib.UInt16 then
         declare
            Input : Read_U16_2.Filter := Read_U16_2.Create;
            Output : Write_U16_2.Filter := Write_U16_2.Create;
         begin
            Input.Set_File_Name (Input_Path);
            Output.Set_Input (Input.Get_Output);
            Output.Set_File_Name (Output_Path);
            Output.Update;
         end;
      elsif Info.Dimension = 3 then
         declare
            Output : Write_I16_3.Filter := Write_I16_3.Create;
         begin
            if Is_Directory (Input_Path) then
               declare
                  Input : Series_I16.Filter := Series_I16.Create;
               begin
                  Input.Set_Directory (Input_Path);
                  Output.Set_Input (Input.Get_Output);
               end;
            else
               declare
                  Input : Read_I16_3.Filter := Read_I16_3.Create;
               begin
                  Input.Set_File_Name (Input_Path);
                  Output.Set_Input (Input.Get_Output);
               end;
            end if;
            Output.Set_File_Name (Output_Path);
            Output.Update;
         end;
      else
         declare
            Input : Read_I16_2.Filter := Read_I16_2.Create;
            Output : Write_I16_2.Filter := Write_I16_2.Create;
         begin
            Input.Set_File_Name (Input_Path);
            Output.Set_Input (Input.Get_Output);
            Output.Set_File_Name (Output_Path);
            Output.Update;
         end;
      end if;
   end Convert_Volume;

   Args : Adaimg_Command.Arg_Array
     (1 .. Integer'Max (1, Ada.Command_Line.Argument_Count));
   Command : Adaimg_Command.Command;
begin
   if Ada.Command_Line.Argument_Count = 0
     or else Ada.Command_Line.Argument_Count > Adaimg_Command.Max_Args
   then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Adaimg_Command.Usage);
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   for I in 1 .. Ada.Command_Line.Argument_Count loop
      if Ada.Command_Line.Argument (I)'Length > Adaimg_Command.Max_Path then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "argument is too long");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;
      Args (I) :=
        Adaimg_Command.Texts.To_Bounded_String (Ada.Command_Line.Argument (I));
   end loop;
   Command :=
     Adaimg_Command.Parse (Args (1 .. Ada.Command_Line.Argument_Count));
   case Command.Mode is
      when Adaimg_Command.Help =>
         Ada.Text_IO.Put_Line (Adaimg_Command.Texts.To_String (Command.Message));
      when Adaimg_Command.Usage_Error =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            Adaimg_Command.Texts.To_String (Command.Message));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      when Adaimg_Command.Identify =>
         declare
            Path : constant String := Adaimg_Command.Texts.To_String (Command.Input);
         begin
            if Is_Directory (Path) or else Volume_Name (Path)'Length > 0 then
               Identify_Volume (Path);
            else
               Run_Identify (Path);
            end if;
         end;
      when Adaimg_Command.Pipeline =>
         declare
            Path : constant String := Adaimg_Command.Texts.To_String (Command.Input);
         begin
            if Is_Directory (Path) or else Volume_Name (Path)'Length > 0 then
               Convert_Volume (Command);
               return;
            end if;
         end;
         declare
            Input : Reader.Filter := Reader.Create;
            Current : Img.Image;
         begin
            Input.Set_File_Name (Adaimg_Command.Texts.To_String (Command.Input));
            Current := Input.Get_Output;
            for I in 1 .. Command.Count loop
               Current := Apply (Command.Ops (I), Current);
            end loop;
            declare
               Output : Writer.Filter := Writer.Create;
            begin
               Output.Set_Input (Current);
               Output.Set_File_Name
                 (Adaimg_Command.Texts.To_String (Command.Output));
               Output.Update;
            end;
         end;
   end case;
exception
   when Event : Itklib.Itk_Error | Itklib.Unsupported_Instantiation =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (Event));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Adaimg;
